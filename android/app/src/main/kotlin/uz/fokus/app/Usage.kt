package uz.fokus.app

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Process
import java.util.Calendar

/** One stretch of time with [pkg] in front. */
data class Stretch(val pkg: String, val start: Long, val end: Long)

class Usage(private val context: Context) {
    private val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager

    fun hasAccess(): Boolean {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        @Suppress("DEPRECATION") // unsafeCheckOpNoThrow needs API 29
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** The app in front at the end of [from]..[to], or [previous] when nothing changed. */
    fun foreground(from: Long, to: Long, previous: String?): String? {
        val events = manager.queryEvents(from, to) ?: return previous
        val event = UsageEvents.Event()
        var current = previous
        while (events.getNextEvent(event)) {
            when (event.eventType) {
                RESUMED -> current = event.packageName
                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> current = null
            }
        }
        return current
    }

    fun stretches(from: Long, to: Long): List<Stretch> {
        // Look back so that an app already open at [from] is counted.
        val events = manager.queryEvents(from - LOOKBACK_MS, to) ?: return emptyList()
        val out = mutableListOf<Stretch>()
        val event = UsageEvents.Event()
        var pkg: String? = null
        var since = 0L
        fun close(at: Long) {
            pkg?.let { if (at > maxOf(since, from)) out += Stretch(it, maxOf(since, from), at) }
            pkg = null
        }
        while (events.getNextEvent(event)) {
            when (event.eventType) {
                RESUMED -> {
                    close(event.timeStamp)
                    pkg = event.packageName
                    since = event.timeStamp
                }
                PAUSED -> if (event.packageName == pkg) close(event.timeStamp)
                UsageEvents.Event.SCREEN_NON_INTERACTIVE, UsageEvents.Event.DEVICE_SHUTDOWN -> close(event.timeStamp)
            }
        }
        close(to)
        return out
    }

    fun usedTodayMs(pkg: String): Long {
        val now = System.currentTimeMillis()
        return stretches(midnight(0), now).filter { it.pkg == pkg }.sumOf { it.end - it.start }
    }

    /**
     * Milliseconds per app for the last [days] days, oldest first, and per hour for today.
     * Android keeps exact events for about a week; older days come from its daily totals.
     */
    fun report(days: Int, excluded: Set<String>): Map<String, Any> {
        val now = System.currentTimeMillis()
        val starts = (days - 1 downTo 0).map { midnight(it) }
        val all = stretches(starts.first(), now).filter { it.pkg !in excluded }
        val perDay = starts.mapIndexed { i, start ->
            val end = starts.getOrNull(i + 1) ?: now
            val apps = totals(all, start, end).ifEmpty { if (end <= now - DAY_MS) dailyTotals(start, end, excluded) else emptyMap() }
            mapOf("date" to dayKey(calendar(start)), "apps" to apps)
        }
        val today = starts.last()
        val hours = (0 until 24).map { h -> totals(all, today + h * HOUR_MS, today + (h + 1) * HOUR_MS).values.sum() }
        return mapOf("days" to perDay, "hours" to hours)
    }

    private fun totals(all: List<Stretch>, from: Long, to: Long): Map<String, Long> {
        val out = HashMap<String, Long>()
        for (s in all) {
            val ms = minOf(s.end, to) - maxOf(s.start, from)
            if (ms > 0) out[s.pkg] = (out[s.pkg] ?: 0) + ms
        }
        return out
    }

    private fun dailyTotals(from: Long, to: Long, excluded: Set<String>): Map<String, Long> =
        manager.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, from, to).orEmpty()
            .filter { it.firstTimeStamp in from until to && it.totalTimeInForeground > 0 && it.packageName !in excluded }
            .groupBy { it.packageName }
            .mapValues { (_, stats) -> stats.sumOf { it.totalTimeInForeground } }

    private fun calendar(ms: Long) = Calendar.getInstance().apply { timeInMillis = ms }

    private fun midnight(daysAgo: Int): Long = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
        add(Calendar.DAY_OF_YEAR, -daysAgo)
    }.timeInMillis

    private companion object {
        const val HOUR_MS = 3_600_000L
        const val DAY_MS = 24 * HOUR_MS
        const val LOOKBACK_MS = 6 * HOUR_MS
        const val RESUMED = 1 // ACTIVITY_RESUMED, named MOVE_TO_FOREGROUND before API 29
        const val PAUSED = 2
    }
}
