package com.example.watch_guard_flutter

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

object DeviceIdentity {
    fun snapshot(context: Context): Map<String, Any?> {
        val packageName = context.packageName.orEmpty()
        val packageInfo = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageInfo(packageName, 0)
            }
        }.getOrNull()

        val versionName = packageInfo?.versionName.orEmpty()
        val versionCode = packageInfo?.let {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                it.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                it.versionCode.toLong()
            }
        }?.takeIf { it > 0L }?.toString().orEmpty()

        return mapOf(
            "vendor" to Build.MANUFACTURER.orEmpty(),
            "model" to Build.MODEL.orEmpty(),
            "osVersion" to androidVersionLabel(),
            "appVersion" to versionLabel(versionName, versionCode),
            "packageName" to packageName,
        )
    }

    private fun androidVersionLabel(): String {
        val release = Build.VERSION.RELEASE.orEmpty()
        return if (release.isBlank()) {
            "Android SDK ${Build.VERSION.SDK_INT}"
        } else {
            "Android $release / SDK ${Build.VERSION.SDK_INT}"
        }
    }

    private fun versionLabel(versionName: String, versionCode: String): String {
        return when {
            versionName.isNotBlank() && versionCode.isNotBlank() ->
                "$versionName+$versionCode"
            versionName.isNotBlank() -> versionName
            versionCode.isNotBlank() -> "build $versionCode"
            else -> ""
        }
    }
}
