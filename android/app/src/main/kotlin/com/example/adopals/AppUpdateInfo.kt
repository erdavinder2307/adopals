package com.solidevelectrosoft.adopals

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Tells lib/app_update.dart which version this is and which store installed it, and opens the store page. */
object AppUpdateInfo {
    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "solidev/app_update").setMethodCallHandler { call, result ->
            when (call.method) {
                "installedApp" -> result.success(
                    try {
                        read(context)
                    } catch (e: Exception) {
                        null
                    }
                )
                "openLink" -> result.success(open(context, call.arguments as? String))
                else -> result.notImplemented()
            }
        }
    }

    /** False when nothing on this phone opens the link. */
    private fun open(context: Context, link: String?): Boolean {
        if (link == null) return false
        return try {
            context.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(link)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION") // the older calls are the only ones below Android 9 and 11
    private fun read(context: Context): Map<String, Any?> {
        val manager = context.packageManager
        val name = context.packageName
        val info = manager.getPackageInfo(name, 0)
        return mapOf(
            "package" to name,
            "versionCode" to if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong(),
            "versionName" to info.versionName,
            "installer" to if (Build.VERSION.SDK_INT >= 30) {
                manager.getInstallSourceInfo(name).installingPackageName
            } else {
                manager.getInstallerPackageName(name)
            },
        )
    }
}
