package uz.fokus.app

import android.content.Context
import android.os.SystemClock
import android.provider.Settings

/** The rules and the running session, kept for the service while Flutter is closed. */
class Store(private val context: Context) {
    private val prefs = context.getSharedPreferences("fokus_native", Context.MODE_PRIVATE)

    val config: Config
        get() = prefs.getString("config", null)?.let { runCatching { Config.parse(it) }.getOrNull() } ?: Config.EMPTY

    fun saveConfig(json: String) {
        Config.parse(json) // a malformed config must not replace a working one
        prefs.edit().putString("config", json).apply()
    }

    var session: Session?
        get() = prefs.getString("session", null)?.let { runCatching { Session.parse(it) }.getOrNull() }
        set(value) = prefs.edit().putString("session", value?.toJson()).apply()

    fun clock() = Clock(
        System.currentTimeMillis(),
        SystemClock.elapsedRealtime(),
        Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0),
    )
}
