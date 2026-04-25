package com.example.watch_guard_flutter

import android.content.Context
import java.io.ByteArrayInputStream
import java.io.ObjectInputStream
import java.text.SimpleDateFormat
import java.util.Base64
import java.util.Date
import java.util.Locale
import java.util.TimeZone

object RuntimePrefs {
    data class HealthConnectSnapshot(
        val available: Boolean,
        val installed: Boolean,
        val settingsAvailable: Boolean,
        val manageAccessAvailable: Boolean,
        val permissionsGranted: Boolean,
        val providerUpdateRequired: Boolean,
        val missingPermissions: List<String>,
    )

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
    private const val KEY_HEALTH_CONNECT_AVAILABLE =
        "flutter.watch_guard.health_connect_available"
    private const val KEY_HEALTH_CONNECT_INSTALLED =
        "flutter.watch_guard.health_connect_installed"
    private const val KEY_HEALTH_CONNECT_SETTINGS_AVAILABLE =
        "flutter.watch_guard.health_connect_settings_available"
    private const val KEY_HEALTH_CONNECT_MANAGE_ACCESS_AVAILABLE =
        "flutter.watch_guard.health_connect_manage_access_available"
    private const val KEY_HEALTH_CONNECT_PERMISSIONS_GRANTED =
        "flutter.watch_guard.health_connect_permissions_granted"
    private const val KEY_HEALTH_CONNECT_PROVIDER_UPDATE_REQUIRED =
        "flutter.watch_guard.health_connect_provider_update_required"
    private const val KEY_HEALTH_CONNECT_MISSING_PERMISSIONS =
        "flutter.watch_guard.health_connect_missing_permissions"
    private const val KEY_HEALTH_CONNECT_RATE_LIMIT_UNTIL_ISO =
        "flutter.watch_guard.health_connect_rate_limit_until_iso"
    private const val KEY_HEALTH_CONNECT_LAST_READ_AT_ISO =
        "flutter.watch_guard.health_connect_last_read_at_iso"
    private const val KEY_HEALTH_CONNECT_LAST_SOURCE_PACKAGE_NAME =
        "flutter.watch_guard.health_connect_last_source_package_name"
    private const val KEY_HEALTH_CONNECT_LAST_SOURCE_LABEL =
        "flutter.watch_guard.health_connect_last_source_label"
    private const val LEGACY_LIST_PREFIX = "This is the prefix for a list."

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

    fun storeHealthConnectSnapshot(
        context: Context,
        snapshot: HealthConnectSnapshot,
    ) {
        prefs(context).edit()
            .putBoolean(KEY_HEALTH_CONNECT_AVAILABLE, snapshot.available)
            .putBoolean(KEY_HEALTH_CONNECT_INSTALLED, snapshot.installed)
            .putBoolean(KEY_HEALTH_CONNECT_SETTINGS_AVAILABLE, snapshot.settingsAvailable)
            .putBoolean(
                KEY_HEALTH_CONNECT_MANAGE_ACCESS_AVAILABLE,
                snapshot.manageAccessAvailable,
            ).putBoolean(
                KEY_HEALTH_CONNECT_PERMISSIONS_GRANTED,
                snapshot.permissionsGranted,
            ).putBoolean(
                KEY_HEALTH_CONNECT_PROVIDER_UPDATE_REQUIRED,
                snapshot.providerUpdateRequired,
            ).putStringSet(
                KEY_HEALTH_CONNECT_MISSING_PERMISSIONS,
                snapshot.missingPermissions.toSet(),
            ).commit()
    }

    fun healthConnectSnapshot(context: Context): HealthConnectSnapshot {
        val prefs = prefs(context)
        val missingPermissions =
            readCompatStringList(
                prefs = prefs,
                key = KEY_HEALTH_CONNECT_MISSING_PERMISSIONS,
            )
        return HealthConnectSnapshot(
            available = prefs.getBoolean(KEY_HEALTH_CONNECT_AVAILABLE, false),
            installed = prefs.getBoolean(KEY_HEALTH_CONNECT_INSTALLED, false),
            settingsAvailable =
                prefs.getBoolean(KEY_HEALTH_CONNECT_SETTINGS_AVAILABLE, false),
            manageAccessAvailable =
                prefs.getBoolean(KEY_HEALTH_CONNECT_MANAGE_ACCESS_AVAILABLE, false),
            permissionsGranted =
                prefs.getBoolean(KEY_HEALTH_CONNECT_PERMISSIONS_GRANTED, false),
            providerUpdateRequired =
                prefs.getBoolean(KEY_HEALTH_CONNECT_PROVIDER_UPDATE_REQUIRED, false),
            missingPermissions = missingPermissions,
        )
    }

    fun healthConnectRateLimitUntilIso(context: Context): String? =
        prefs(context).getString(KEY_HEALTH_CONNECT_RATE_LIMIT_UNTIL_ISO, null)

    fun markHealthConnectReadAttempt(context: Context) {
        prefs(context).edit()
            .putString(KEY_HEALTH_CONNECT_LAST_READ_AT_ISO, utcNowIso())
            .commit()
    }

    fun markHealthConnectRateLimited(
        context: Context,
        blockedUntilIso: String,
    ) {
        prefs(context).edit()
            .putString(KEY_HEALTH_CONNECT_LAST_READ_AT_ISO, utcNowIso())
            .putString(KEY_HEALTH_CONNECT_RATE_LIMIT_UNTIL_ISO, blockedUntilIso)
            .commit()
    }

    fun clearHealthConnectRateLimit(context: Context) {
        prefs(context).edit()
            .putString(KEY_HEALTH_CONNECT_LAST_READ_AT_ISO, utcNowIso())
            .remove(KEY_HEALTH_CONNECT_RATE_LIMIT_UNTIL_ISO)
            .commit()
    }

    fun healthConnectLastSourcePackageName(context: Context): String? =
        prefs(context).getString(KEY_HEALTH_CONNECT_LAST_SOURCE_PACKAGE_NAME, null)
            ?.takeIf { it.isNotBlank() }

    fun healthConnectLastSourceLabel(context: Context): String? =
        prefs(context).getString(KEY_HEALTH_CONNECT_LAST_SOURCE_LABEL, null)
            ?.takeIf { it.isNotBlank() }

    fun storeHealthConnectLastSource(
        context: Context,
        packageName: String,
        label: String?,
    ) {
        prefs(context).edit()
            .putString(KEY_HEALTH_CONNECT_LAST_SOURCE_PACKAGE_NAME, packageName)
            .putString(KEY_HEALTH_CONNECT_LAST_SOURCE_LABEL, label ?: packageName)
            .commit()
    }

    private fun readCompatStringList(
        prefs: android.content.SharedPreferences,
        key: String,
    ): List<String> {
        val raw = prefs.all[key] ?: return emptyList()
        val values =
            when (raw) {
                is Set<*> -> decodeCompatStringSet(raw.filterIsInstance<String>())
                is String -> decodeLegacyStringList(raw)
                else -> emptyList()
            }

        if (raw !is Set<*>) {
            prefs.edit()
                .remove(key)
                .putStringSet(key, values.toSet())
                .commit()
        }

        return values
    }

    private fun decodeCompatStringSet(raw: List<String>): List<String> {
        val normalized = raw.map(String::trim).filter(String::isNotEmpty)
        if (normalized.size == 1) {
            val decoded = decodeLegacyStringList(normalized.first())
            if (decoded != listOf(normalized.first())) {
                return decoded
            }
        }
        return normalized.sorted()
    }

    private fun decodeLegacyStringList(raw: String): List<String> {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) {
            return emptyList()
        }

        val compact = trimmed.filterNot(Char::isWhitespace)
        val decoded =
            runCatching { Base64.getMimeDecoder().decode(compact) }
                .getOrNull()
                ?: return decodeFallbackStringList(trimmed)
        val prefixBytes = LEGACY_LIST_PREFIX.toByteArray(Charsets.UTF_8)
        if (decoded.size <= prefixBytes.size ||
            !decoded.copyOfRange(0, prefixBytes.size).contentEquals(prefixBytes)
        ) {
            return decodeFallbackStringList(trimmed)
        }

        val payload = decoded.copyOfRange(prefixBytes.size, decoded.size)
        val legacyList =
            runCatching {
                ObjectInputStream(ByteArrayInputStream(payload)).use { stream ->
                    @Suppress("UNCHECKED_CAST")
                    stream.readObject() as? List<*>
                }
            }.getOrNull()

        return legacyList
            ?.filterIsInstance<String>()
            ?.sorted()
            ?: decodeFallbackStringList(trimmed)
    }

    private fun decodeFallbackStringList(raw: String): List<String> {
        return raw.split(',')
            .map(String::trim)
            .filter(String::isNotEmpty)
            .sorted()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun utcNowIso(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date())
    }
}
