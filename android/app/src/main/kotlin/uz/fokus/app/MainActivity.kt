package uz.fokus.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Android side of `uz.fokus/blocker` (lib/core/blocker.dart). */
class MainActivity : FlutterActivity() {
    private val background = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val store by lazy { Store(applicationContext) }
    private val apps by lazy { Apps(applicationContext) }
    private val usage by lazy { Usage(applicationContext) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.fokus/blocker").setMethodCallHandler(::handle)
    }

    override fun onDestroy() {
        background.shutdown()
        super.onDestroy()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "permissions" -> result.success(
                mapOf(
                    "usage" to usage.hasAccess(),
                    "overlay" to Settings.canDrawOverlays(this),
                    "notifications" to NotificationManagerCompat.from(this).areNotificationsEnabled(),
                ),
            )
            "requestPermission" -> {
                requestPermission(call.argument<String>("kind"))
                result.success(null)
            }
            "applyConfig" -> {
                store.saveConfig(call.argument<String>("config")!!)
                FocusService.sync(this)
                result.success(null)
            }
            "startSession" -> {
                if (store.session?.let { it.strict && it.remainingMs(store.clock()) > 0 } == true) {
                    result.error("strict", "a strict session is running", null)
                    return
                }
                val ms = call.argument<Number>("ms")!!.toLong()
                require(ms in 1..DAY_MS) { "bad session length $ms" }
                store.session = Session.start(
                    store.clock(),
                    ms,
                    call.argument<Boolean>("blockAll")!!,
                    call.argument<Boolean>("strict")!!,
                    call.argument<String>("goal")!!,
                )
                FocusService.sync(this)
                result.success(null)
            }
            "pauseSession" -> change(result) { if (it.strict) it else it.pause(store.clock()) }
            "resumeSession" -> change(result) { it.resume(store.clock()) }
            "stopSession" -> change(result) { if (it.strict && it.remainingMs(store.clock()) > 0) it else null }
            "state" -> offMain(result, ::state)
            "apps" -> offMain(result) { apps.launchable() }
            "icon" -> offMain(result) { apps.iconPng(call.argument<String>("id")!!) }
            "usage" -> offMain(result) {
                if (!usage.hasAccess()) null else usage.report(call.argument<Int>("days")!!, apps.system())
            }
            else -> result.notImplemented()
        }
    }

    private fun change(result: MethodChannel.Result, update: (Session) -> Session?) {
        store.session?.let { store.session = update(it) }
        FocusService.sync(this)
        result.success(null)
    }

    private fun state(): Map<String, Any?> {
        val clock = store.clock()
        val session = store.session?.takeIf { it.remainingMs(clock) > 0 }
        val limits = store.config.limitMinutes
        val exhausted = if (limits.isEmpty() || !usage.hasAccess()) emptyList() else {
            limits.filter { (pkg, minutes) -> usage.usedTodayMs(pkg) >= minutes * 60_000L }.keys.toList()
        }
        return mapOf(
            "session" to session?.let {
                mapOf("startedAt" to it.startedAt, "totalMs" to it.totalMs, "remainingMs" to it.remainingMs(clock), "paused" to it.paused, "strict" to it.strict)
            },
            "exhausted" to exhausted,
        )
    }

    private fun offMain(result: MethodChannel.Result, work: () -> Any?) {
        background.execute {
            val answer = runCatching(work)
            main.post { answer.fold(result::success) { result.error("native", it.message, null) } }
        }
    }

    private fun requestPermission(kind: String?) {
        val own = Uri.parse("package:$packageName")
        val intents = when (kind) {
            "usage" -> listOf(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, own), Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            "overlay" -> listOf(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, own), Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
            "notifications" -> {
                val asked = getPreferences(MODE_PRIVATE)
                val firstTime = !asked.getBoolean("asked_notifications", false)
                if (Build.VERSION.SDK_INT >= 33 && firstTime && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                    asked.edit().putBoolean("asked_notifications", true).apply()
                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                    return
                }
                listOf(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
            }
            // Battery limits and, on Xiaomi and others, autostart live on the app's own page.
            else -> listOf(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, own))
        }
        // Not every phone accepts the direct link to one app's switch.
        intents.firstOrNull { runCatching { startActivity(it) }.isSuccess }
    }

    private companion object {
        const val DAY_MS = 86_400_000L
    }
}
