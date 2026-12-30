package uz.fokus.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar

class RulesTest {
    private val insta = "com.instagram.android"
    private val phone = "com.android.dialer"

    // 2026-12-30 is a Wednesday (3).
    private fun at(day: Int, hour: Int, minute: Int = 0) = Calendar.getInstance().apply {
        clear()
        set(2026, Calendar.DECEMBER, day, hour, minute)
    }

    private fun clock(at: Calendar = at(30, 12), elapsed: Long = 1_000_000, boot: Int = 1) = Clock(at.timeInMillis, elapsed, boot)
    private fun config(enabled: Boolean = true, limits: Map<String, Int> = emptyMap(), schedules: List<Schedule> = emptyList()) =
        Config(enabled, setOf(insta, phone), limits, schedules, emptyMap())

    private fun reason(pkg: String, c: Config, s: Session?, k: Clock = clock(), used: Long = 0) = decide(pkg, c, s, setOf(phone), k) { used }

    @Test fun `session blocks chosen apps and leaves the phone and others open`() {
        val s = Session.start(clock(), 60_000, blockAll = false, strict = true, goal = "")
        assertEquals(BlockReason.SESSION, reason(insta, config(), s))
        assertNull(reason(phone, config(), s))
        assertNull(reason("com.book", config(), s))
    }

    @Test fun `full detox blocks everything except essentials`() {
        val s = Session.start(clock(), 60_000, blockAll = true, strict = false, goal = "")
        assertEquals(BlockReason.SESSION, reason("com.book", config(), s))
        assertNull(reason(phone, config(), s))
    }

    @Test fun `paused session, finished session and master switch off do not block`() {
        val s = Session.start(clock(), 60_000, blockAll = true, strict = false, goal = "")
        assertNull(reason(insta, config(), s.pause(clock())))
        assertNull(reason(insta, config(), s, clock(elapsed = 1_060_000)))
        assertNull(reason(insta, config(enabled = false), s))
    }

    @Test fun `emergency alerts stay open in full detox`() {
        val s = Session.start(clock(), 60_000, blockAll = true, strict = true, goal = "")
        assertNull(reason("com.google.android.cellbroadcastreceiver", config(), s))
    }

    @Test fun `after a reboot the session is anchored to the monotonic clock again`() {
        val s = Session.start(clock(), 3_600_000, blockAll = false, strict = true, goal = "")
        val booted = clock(at(30, 12, 20), elapsed = 5_000, boot = 2)
        val again = s.anchored(booted)
        assertEquals(2_400_000, again.remainingMs(booted))
        assertEquals(2_395_000, again.remainingMs(clock(at(31, 12), elapsed = 10_000, boot = 2)))
        assertEquals(s, s.anchored(clock()))
    }

    @Test fun `moving the wall clock forward does not end the session`() {
        val s = Session.start(clock(), 60_000, blockAll = false, strict = true, goal = "")
        assertEquals(50_000, s.remainingMs(clock(at(31, 12), elapsed = 1_010_000)))
    }

    @Test fun `after a reboot the wall clock decides and never exceeds the total`() {
        val s = Session.start(clock(), 3_600_000, blockAll = false, strict = true, goal = "")
        assertEquals(1_800_000, s.remainingMs(clock(at(30, 12, 30), elapsed = 5, boot = 2)))
        assertEquals(3_600_000, s.remainingMs(clock(at(29, 12), elapsed = 5, boot = 2)))
    }

    @Test fun `pause keeps the remaining time and survives json`() {
        val s = Session.start(clock(), 60_000, blockAll = false, strict = false, goal = "Dars").pause(clock(elapsed = 1_020_000))
        val back = Session.parse(s.toJson())
        assertEquals(s, back)
        assertEquals(40_000, back.resume(clock(elapsed = 9_000_000)).remainingMs(clock(elapsed = 9_000_000)))
    }

    @Test fun `limit blocks once the minutes are used`() {
        val c = config(limits = mapOf(insta to 30))
        assertNull(reason(insta, c, null, used = 29 * 60_000L))
        assertEquals(BlockReason.LIMIT, reason(insta, c, null, used = 30 * 60_000L))
    }

    @Test fun `weekly schedule is active only on its days and hours`() {
        val s = Schedule("Dars", setOf(3), null, 10 * 60, 12 * 60)
        assertTrue(s.activeAt(at(30, 10)))
        assertFalse(s.activeAt(at(30, 12)))
        assertFalse(s.activeAt(at(31, 10)))
        assertEquals(BlockReason.SCHEDULE, reason(insta, config(schedules = listOf(s)), null, clock(at(30, 11))))
    }

    @Test fun `overnight schedule continues after midnight`() {
        val s = Schedule("Uyqu", setOf(3), null, 23 * 60, 7 * 60)
        assertTrue(s.activeAt(at(30, 23, 30)))
        assertTrue(s.activeAt(at(31, 6)))
        assertFalse(s.activeAt(at(30, 6)))
    }

    @Test fun `one-time item runs on its date only`() {
        val s = Schedule("Imtihon", emptySet(), "2026-12-30", 600, 660)
        assertTrue(s.activeAt(at(30, 10, 30)))
        assertFalse(s.activeAt(at(31, 10, 30)))
    }

    @Test fun `config is read as Dart writes it`() {
        val c = Config.parse(
            """{"enabled":true,"blocked":["a"],"limits":{"b":15},"schedules":[{"title":"T","days":[],"date":"2026-12-30","start":1,"end":2}],"texts":{"k":"v"}}""",
        )
        assertEquals(Config(true, setOf("a"), mapOf("b" to 15), listOf(Schedule("T", emptySet(), "2026-12-30", 1, 2)), mapOf("k" to "v")), c)
    }
}
