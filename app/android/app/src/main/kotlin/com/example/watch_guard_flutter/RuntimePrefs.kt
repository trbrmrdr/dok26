package com.example.watch_guard_flutter

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

object RuntimePrefs {
    private const val PREFS_NAME = "FlutterSharedPreferences"
    private const val KEY_BOOT_PENDING = "flutter.watch_guard.runtime_boot_pending"
    private const val KEY_BOOT_AT_ISO = "flutter.watch_guard.runtime_boot_at_iso"
    private const val KEY_RUNTIME_SERVICE_ACTIVE =
        "flutter.watch_guard.runtime_service_active"
    private const val KEY_RUNTIME_SERVICE_STARTED_AT_ISO =
        "flutter.watch_guard.runtime_service_started_at_iso"
    private const val KEY_RUNTIME_SERVICE_HEARTBEAT_AT_ISO =
        "flutter.watch_guard.runtime_service_heartbeat_at_iso"
    private const val KEY_RUNTIME_SERVICE_REASON =
        "flutter.watch_guard.runtime_service_reason"

    fun markBootRecoveryPending(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_BOOT_PENDING, true)
            .putString(KEY_BOOT_AT_ISO, utcNowIso())
            .commit()
    }

    fun consumeBootRecoverySignal(context: Context): Map<String, Any?> {
        val prefs = prefs(context)
        val pending = prefs.getBoolean(KEY_BOOT_PENDING, false)
        val bootAtIso = prefs.getString(KEY_BOOT_AT_ISO, null)
        if (pending) {
            prefs.edit()
                .putBoolean(KEY_BOOT_PENDING, false)
                .commit()
        }
        return mapOf(
            "pending" to pending,
            "bootAtIso" to bootAtIso,
        )
    }

    fun markRuntimeServiceStarted(
        context: Context,
        reason: String,
    ) {
        val nowIso = utcNowIso()
        prefs(context).edit()
            .putBoolean(KEY_RUNTIME_SERVICE_ACTIVE, true)
            .putString(KEY_RUNTIME_SERVICE_STARTED_AT_ISO, nowIso)
            .putString(KEY_RUNTIME_SERVICE_HEARTBEAT_AT_ISO, nowIso)
            .putString(KEY_RUNTIME_SERVICE_REASON, reason)
            .commit()
    }

    fun markRuntimeServiceHeartbeat(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_RUNTIME_SERVICE_ACTIVE, true)
            .putString(KEY_RUNTIME_SERVICE_HEARTBEAT_AT_ISO, utcNowIso())
            .commit()
    }

    fun markRuntimeServiceStopped(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_RUNTIME_SERVICE_ACTIVE, false)
            .putString(KEY_RUNTIME_SERVICE_HEARTBEAT_AT_ISO, utcNowIso())
            .commit()
    }

    fun runtimeServiceSnapshot(context: Context): Map<String, Any?> {
        val prefs = prefs(context)
        return mapOf(
            "runtimeServiceActive" to prefs.getBoolean(KEY_RUNTIME_SERVICE_ACTIVE, false),
            "runtimeServiceStartedAtIso" to prefs.getString(KEY_RUNTIME_SERVICE_STARTED_AT_ISO, null),
            "runtimeServiceHeartbeatAtIso" to prefs.getString(KEY_RUNTIME_SERVICE_HEARTBEAT_AT_ISO, null),
            "runtimeServiceReason" to prefs.getString(KEY_RUNTIME_SERVICE_REASON, null),
        )
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun utcNowIso(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date())
    }
}
