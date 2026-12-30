package uz.fokus.app

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** A plan item that blocks apps while it runs. Minutes are counted from midnight, days are 1 (Monday) to 7. */
data class Schedule(
    val title: String,
    val days: Set<Int>,
    val date: String?,
    val start: Int,
    val end: Int,
) {
    private fun occursOn(day: Calendar): Boolean =
        if (days.isEmpty()) date == dayKey(day) else isoWeekday(day) in days

    /** True while [now] is inside the item, including one that crosses midnight. */
    fun activeAt(now: Calendar): Boolean {
        val minute = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        if (start < end) return minute in start until end && occursOn(now)
        val yesterday = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, -1) }
        return (minute >= start && occursOn(now)) || (minute < end && occursOn(yesterday))
    }
}

data class Config(
    val enabled: Boolean,
    val blocked: Set<String>,
    val limitMinutes: Map<String, Int>,
    val schedules: List<Schedule>,
    val texts: Map<String, String>,
) {
    fun hasStandingRules(): Boolean = enabled && (limitMinutes.isNotEmpty() || (schedules.isNotEmpty() && blocked.isNotEmpty()))

    fun text(key: String): String = texts[key] ?: ""

    companion object {
        val EMPTY = Config(false, emptySet(), emptyMap(), emptyList(), emptyMap())

        fun parse(json: String): Config {
            val o = JSONObject(json)
            return Config(
                enabled = o.optBoolean("enabled", true),
                blocked = strings(o.optJSONArray("blocked")).toSet(),
                limitMinutes = o.optJSONObject("limits")?.let { l -> l.keys().asSequence().associateWith { l.getInt(it) } } ?: emptyMap(),
                schedules = objects(o.optJSONArray("schedules")).map { s ->
                    Schedule(
                        title = s.optString("title"),
                        days = s.optJSONArray("days")?.let { d -> (0 until d.length()).map { d.getInt(it) }.toSet() } ?: emptySet(),
                        date = if (s.isNull("date")) null else s.optString("date"),
                        start = s.getInt("start"),
                        end = s.getInt("end"),
                    )
                },
                texts = o.optJSONObject("texts")?.let { t -> t.keys().asSequence().associateWith { t.getString(it) } } ?: emptyMap(),
            )
        }

        private fun strings(a: JSONArray?): List<String> = if (a == null) emptyList() else (0 until a.length()).map { a.getString(it) }
        private fun objects(a: JSONArray?): List<JSONObject> = if (a == null) emptyList() else (0 until a.length()).map { a.getJSONObject(it) }
    }
}

/**
 * A running focus session. The end is kept on two clocks: the monotonic one,
 * so moving the phone's clock forward does not end the session, and the wall
 * clock, which takes over after a reboot resets the monotonic one.
 */
data class Session(
    val startedAt: Long,
    val totalMs: Long,
    val endElapsed: Long,
    val endWall: Long,
    val bootCount: Int,
    val pausedRemainingMs: Long?,
    val blockAll: Boolean,
    val strict: Boolean,
    val goal: String,
) {
    val paused: Boolean get() = pausedRemainingMs != null

    fun remainingMs(clock: Clock): Long {
        pausedRemainingMs?.let { return it }
        val left = if (clock.bootCount == bootCount) endElapsed - clock.elapsed else endWall - clock.wall
        return left.coerceIn(0, totalMs)
    }

    fun pause(clock: Clock): Session = copy(pausedRemainingMs = remainingMs(clock))

    fun resume(clock: Clock): Session {
        val left = pausedRemainingMs ?: return this
        return copy(
            pausedRemainingMs = null,
            endElapsed = clock.elapsed + left,
            endWall = clock.wall + left,
            bootCount = clock.bootCount,
        )
    }

    /** After a reboot: back onto the monotonic clock, so that later clock changes do not count. */
    fun anchored(clock: Clock): Session = if (paused || clock.bootCount == bootCount) this else pause(clock).resume(clock)

    fun toJson(): String = JSONObject()
        .put("startedAt", startedAt).put("totalMs", totalMs).put("endElapsed", endElapsed).put("endWall", endWall)
        .put("bootCount", bootCount).put("paused", pausedRemainingMs ?: -1L)
        .put("blockAll", blockAll).put("strict", strict).put("goal", goal).toString()

    companion object {
        fun start(clock: Clock, totalMs: Long, blockAll: Boolean, strict: Boolean, goal: String) = Session(
            clock.wall, totalMs, clock.elapsed + totalMs, clock.wall + totalMs, clock.bootCount, null, blockAll, strict, goal,
        )

        fun parse(json: String): Session {
            val o = JSONObject(json)
            return Session(
                o.getLong("startedAt"), o.getLong("totalMs"), o.getLong("endElapsed"), o.getLong("endWall"),
                o.getInt("bootCount"), o.getLong("paused").takeIf { it >= 0 },
                o.getBoolean("blockAll"), o.getBoolean("strict"), o.getString("goal"),
            )
        }
    }
}

data class Clock(val wall: Long, val elapsed: Long, val bootCount: Int)

enum class BlockReason { SESSION, SCHEDULE, LIMIT }

/**
 * Why [pkg] is blocked now, or null. [essential] apps (phone, SMS, settings,
 * launcher) always stay open. [usedMs] is asked only for apps with a limit.
 */
fun decide(
    pkg: String,
    config: Config,
    session: Session?,
    essential: Set<String>,
    clock: Clock,
    usedMs: (String) -> Long,
): BlockReason? {
    // Government emergency alerts; each maker names the package a little differently.
    if (!config.enabled || pkg in essential || "cellbroadcast" in pkg) return null
    val running = session != null && !session.paused && session.remainingMs(clock) > 0
    if (running && (session.blockAll || pkg in config.blocked)) return BlockReason.SESSION
    if (pkg in config.blocked) {
        val now = Calendar.getInstance().apply { timeInMillis = clock.wall }
        if (config.schedules.any { it.activeAt(now) }) return BlockReason.SCHEDULE
    }
    val limit = config.limitMinutes[pkg] ?: return null
    return if (usedMs(pkg) >= limit * 60_000L) BlockReason.LIMIT else null
}

fun isoWeekday(day: Calendar): Int = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1

fun dayKey(day: Calendar): String =
    "%04d-%02d-%02d".format(java.util.Locale.US, day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH))
