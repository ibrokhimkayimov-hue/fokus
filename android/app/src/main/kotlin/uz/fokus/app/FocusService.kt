package uz.fokus.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Watches which app is in front and covers blocked ones. Runs only while there
 * is a session, a limit or a schedule to enforce, and rests while the screen is off.
 *
 * shortcut: split screen and picture-in-picture show a second app that usage
 * events do not report as front; revisit if users abuse it.
 */
class FocusService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private lateinit var thread: HandlerThread
    private lateinit var worker: Handler
    private lateinit var store: Store
    private lateinit var usage: Usage
    private lateinit var screen: BlockScreen
    private lateinit var essential: Set<String>

    @Volatile private var config = Config.EMPTY
    @Volatile private var session: Session? = null
    @Volatile private var dead = false
    private var front: String? = null
    private var checkedUntil = 0L
    private var usedPkg: String? = null
    private var usedMs = 0L
    private var usedAt = 0L

    private val tick = object : Runnable {
        override fun run() {
            // One failed check must not end the enforcement.
            runCatching { check() }.onFailure { Log.e(TAG, "check failed", it) }
            worker.removeCallbacks(this)
            if (interactive()) worker.postDelayed(this, POLL_MS)
        }
    }

    private val screenEvents = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            worker.removeCallbacks(tick)
            watch()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        store = Store(this)
        usage = Usage(this)
        screen = BlockScreen(this)
        essential = Apps(this).essential()
        thread = HandlerThread("fokus-watch").apply { start() }
        worker = Handler(thread.looper)
        val filter = IntentFilter(Intent.ACTION_SCREEN_ON).apply { addAction(Intent.ACTION_SCREEN_OFF); addAction(ACTION_FINISH) }
        ContextCompat.registerReceiver(this, screenEvents, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        config = store.config
        session = store.session
        val type = if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0
        ServiceCompat.startForeground(this, NOTE_RUNNING, runningNote(), type)
        worker.removeCallbacks(tick)
        worker.post {
            config = store.config
            session = store.session?.let { saved -> saved.anchored(store.clock()).also { if (it != saved) store.session = it } }
            usedPkg = null
            watch()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        dead = true
        unregisterReceiver(screenEvents)
        alarms().cancel(finishAlarm())
        thread.quitSafely()
        main.post { screen.hide() }
        super.onDestroy()
    }

    /** Polls while the screen is on. With it off only the end of the session matters. */
    private fun watch() {
        alarms().cancel(finishAlarm())
        if (interactive()) {
            worker.post {
                essential = Apps(this).essential() // the default launcher or dialer may have changed
                tick.run()
            }
            return
        }
        val left = session?.takeIf { !it.paused }?.remainingMs(store.clock()) ?: return
        if (left == 0L) {
            worker.post { runCatching { check() }.onFailure { Log.e(TAG, "finish failed", it) } }
            return
        }
        worker.postDelayed(tick, left + FINISH_SLACK_MS)
        // Handler time stops in deep sleep, an alarm does not.
        alarms().setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + left + FINISH_SLACK_MS, finishAlarm())
    }

    private fun interactive() = (getSystemService(POWER_SERVICE) as PowerManager).isInteractive

    private fun alarms() = getSystemService(ALARM_SERVICE) as AlarmManager

    private fun finishAlarm(): PendingIntent =
        PendingIntent.getBroadcast(this, 0, Intent(ACTION_FINISH).setPackage(packageName), PendingIntent.FLAG_IMMUTABLE)

    private fun check() {
        val clock = store.clock()
        session?.let { if (!it.paused && it.remainingMs(clock) == 0L) finish() }
        if (session == null && !config.hasStandingRules()) {
            stopSelf()
            return
        }
        // The first look goes back far enough to find an app opened long ago.
        val from = if (checkedUntil == 0L || checkedUntil > clock.wall) clock.wall - FIRST_LOOK_MS else checkedUntil - OVERLAP_MS
        front = usage.foreground(from, clock.wall, front)
        checkedUntil = clock.wall

        val pkg = front
        val reason = pkg?.let { decide(it, config, session, essential, clock, ::usedToday) }
        if (reason == null) {
            main.post { screen.hide() }
            return
        }
        val message = when (reason) {
            BlockReason.SESSION -> config.text("sessionBody").replace("{time}", hms(session?.remainingMs(clock) ?: 0))
            BlockReason.SCHEDULE -> config.text("scheduleBody")
            BlockReason.LIMIT -> config.text("limitBody")
        }
        main.post { if (!dead) screen.show(config.text("blockTitle"), message, config.text("blockButton")) }
    }

    /** Reading a day of events is slow, so the total is refreshed every few seconds and extrapolated never. */
    private fun usedToday(pkg: String): Long {
        val now = System.currentTimeMillis()
        if (pkg != usedPkg || now - usedAt !in 0..USED_REFRESH_MS) {
            usedMs = usage.usedTodayMs(pkg)
            usedPkg = pkg
            usedAt = now
        }
        return usedMs
    }

    private fun finish() {
        val saved = store.session
        if (saved != session) { // a new session was started in the meantime
            session = saved
            return
        }
        session = null
        store.session = null
        val notes = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        notes.notify(NOTE_DONE, note(CHANNEL_DONE, config.text("doneTitle"), config.text("doneBody")).setAutoCancel(true).build())
        notes.notify(NOTE_RUNNING, runningNote())
    }

    private fun runningNote(): Notification {
        createChannels()
        val s = session
        val builder = note(CHANNEL_RUNNING, s?.goal?.ifEmpty { null } ?: config.text("guardTitle"), config.text("guardBody"))
            .setOngoing(true).setSilent(true)
        if (s != null && !s.paused) {
            builder.setUsesChronometer(true).setChronometerCountDown(true).setWhen(System.currentTimeMillis() + s.remainingMs(store.clock()))
        }
        return builder.build()
    }

    private fun note(channel: String, title: String, body: String): NotificationCompat.Builder {
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        return NotificationCompat.Builder(this, channel)
            .setSmallIcon(R.drawable.ic_stat_fokus).setContentTitle(title).setContentText(body).setContentIntent(open)
    }

    private fun createChannels() {
        val notes = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        notes.createNotificationChannel(NotificationChannel(CHANNEL_RUNNING, config.text("guardTitle").ifEmpty { "FOKUS" }, NotificationManager.IMPORTANCE_LOW))
        notes.createNotificationChannel(NotificationChannel(CHANNEL_DONE, config.text("doneTitle").ifEmpty { "FOKUS" }, NotificationManager.IMPORTANCE_HIGH))
    }

    private fun hms(ms: Long): String {
        val s = (ms + 999) / 1000
        return "%02d:%02d:%02d".format(java.util.Locale.US, s / 3600, s / 60 % 60, s % 60)
    }

    companion object {
        private const val TAG = "FocusService"
        private const val ACTION_FINISH = "uz.fokus.app.FINISH"
        private const val POLL_MS = 500L
        private const val FINISH_SLACK_MS = 500L
        private const val OVERLAP_MS = 2_000L
        private const val FIRST_LOOK_MS = 6 * 3_600_000L
        private const val USED_REFRESH_MS = 5_000L
        private const val NOTE_RUNNING = 9001
        private const val NOTE_DONE = 9002
        private const val CHANNEL_RUNNING = "fokus_running"
        private const val CHANNEL_DONE = "fokus_done"

        /** Starts, refreshes or stops the service to match the stored rules. */
        fun sync(context: Context) {
            val store = Store(context)
            val intent = Intent(context, FocusService::class.java)
            if (store.session != null || store.config.hasStandingRules()) {
                ContextCompat.startForegroundService(context, intent)
            } else {
                context.stopService(intent)
            }
        }
    }
}
