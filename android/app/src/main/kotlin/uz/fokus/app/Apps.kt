package uz.fokus.app

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.provider.Settings
import android.provider.Telephony
import android.telecom.TelecomManager
import java.io.ByteArrayOutputStream

/** Apps with a launcher icon, and the ones that must never be blocked. */
class Apps(private val context: Context) {
    private val pm: PackageManager = context.packageManager

    fun launchable(): List<Map<String, String>> {
        val hidden = essential()
        return packages(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER))
            .filter { it !in hidden }
            .map { mapOf("id" to it, "name" to label(it), "category" to category(it)) }
            .sortedBy { it.getValue("name").lowercase() }
    }

    fun label(pkg: String): String =
        runCatching { pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString() }.getOrDefault(pkg)

    fun iconPng(pkg: String): ByteArray? = runCatching {
        val bitmap = Bitmap.createBitmap(ICON_PX, ICON_PX, Bitmap.Config.ARGB_8888)
        pm.getApplicationIcon(pkg).apply { setBounds(0, 0, ICON_PX, ICON_PX) }.draw(Canvas(bitmap))
        ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
            it.toByteArray()
        }
    }.getOrNull()

    private fun category(pkg: String): String = when (runCatching { pm.getApplicationInfo(pkg, 0).category }.getOrNull()) {
        ApplicationInfo.CATEGORY_GAME -> "game"
        ApplicationInfo.CATEGORY_SOCIAL -> "social"
        ApplicationInfo.CATEGORY_VIDEO -> "video"
        else -> "other"
    }

    /** The launcher, keyboard and system surfaces: never blocked, never counted as usage. */
    fun system(): Set<String> = buildSet {
        addAll(listOf(context.packageName, "android", "com.android.systemui"))
        addAll(packages(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)).filter { it != "com.android.settings" })
        Settings.Secure.getString(context.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)?.substringBefore('/')?.let(::add)
    }

    /** Calls, SMS, emergency and system settings stay open in every mode. */
    fun essential(): Set<String> = system() + buildSet {
        addAll(packages(Intent(Intent.ACTION_DIAL, Uri.parse("tel:"))).filter(::preinstalled))
        (context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager)?.defaultDialerPackage?.let(::add)
        Telephony.Sms.getDefaultSmsPackage(context)?.let(::add)
        addAll(packages(Intent(Settings.ACTION_SETTINGS)).filter(::preinstalled))
        addAll(ALWAYS_OPEN)
    }

    /** A messenger may offer to dial too; only the phone's own apps earn the exception by that. */
    private fun preinstalled(pkg: String): Boolean =
        runCatching { pm.getApplicationInfo(pkg, 0).flags and ApplicationInfo.FLAG_SYSTEM != 0 }.getOrDefault(false)

    private fun packages(intent: Intent): List<String> =
        pm.queryIntentActivities(intent, 0).map { it.activityInfo.packageName }.distinct()

    private companion object {
        const val ICON_PX = 128
        val ALWAYS_OPEN = listOf(
            "com.android.phone", "com.android.server.telecom", "com.android.incallui", "com.samsung.android.incallui",
            "com.android.emergency", "com.google.android.apps.safetyhub", "com.android.settings",
            "com.android.permissioncontroller", "com.google.android.permissioncontroller",
            "com.android.packageinstaller", "com.google.android.packageinstaller", "com.miui.securitycenter",
        )
    }
}
