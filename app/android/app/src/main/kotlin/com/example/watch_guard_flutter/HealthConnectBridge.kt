package com.example.watch_guard_flutter

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.aggregate.AggregateMetric
import androidx.health.connect.client.feature.ExperimentalFeatureAvailabilityApi
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.records.metadata.DataOrigin
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Duration
import java.time.Instant
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull

object HealthConnectBridge {
    const val providerPackageName = "com.google.android.apps.healthdata"
    private const val logTag = "WG_HC"
    private const val rateLimitBackoffMinutes = 5L
    private const val permissionRequestAction = "androidx.health.ACTION_REQUEST_PERMISSIONS"
    private const val settingsAction = "androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"
    private const val backgroundReadPermission =
        "android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND"

    private val dataReadPermissions: Set<String> =
        setOf(
            HealthPermission.getReadPermission(HeartRateRecord::class),
            HealthPermission.getReadPermission(OxygenSaturationRecord::class),
            HealthPermission.getReadPermission(StepsRecord::class),
        )

    @Suppress("UNUSED_PARAMETER")
    fun requiredReadPermissions(context: Context): Set<String> =
        dataReadPermissions

    fun optionalBackgroundReadPermissions(context: Context): Set<String> =
        if (backgroundReadAvailable(context)) {
            setOf(backgroundReadPermission)
        } else {
            emptySet()
        }

    data class RuntimeStatus(
        val available: Boolean,
        val installed: Boolean,
        val settingsAvailable: Boolean,
        val manageAccessAvailable: Boolean,
        val permissionsGranted: Boolean,
        val providerUpdateRequired: Boolean,
        val permissionRequestAvailable: Boolean,
        val manualPermissionMode: Boolean,
        val unsupportedReason: String?,
        val missingPermissions: List<String>,
    )

    data class MetricsPayload(
        val status: String,
        val message: String,
        val sampledAtIso: String,
        val samples: List<Map<String, Any?>>,
        val missingPermissions: List<String>,
        val heartRate: Int?,
        val spo2: Int?,
        val steps: Int?,
        val activeCaloriesKcal: Int?,
        val totalCaloriesKcal: Int?,
        val sourcePackageName: String?,
        val sourceLabel: String?,
    ) {
        fun toChannelMap(): Map<String, Any?> {
            return mapOf(
                "status" to status,
                "message" to message,
                "device" to null,
                "services" to emptyList<Map<String, Any?>>(),
                "samples" to samples,
                "missingPermissions" to missingPermissions,
                "sampledAtIso" to sampledAtIso,
                "batteryPct" to null,
                "heartRate" to heartRate,
                "spo2" to spo2,
                "steps" to steps,
                "activeCaloriesKcal" to activeCaloriesKcal,
                "totalCaloriesKcal" to totalCaloriesKcal,
                "sourcePackageName" to sourcePackageName,
                "sourceLabel" to sourceLabel,
                "hasBatteryService" to false,
                "hasHeartRateService" to (heartRate != null),
                "hasPulseOxService" to (spo2 != null),
            )
        }
    }

    private data class LatestMetricValue<T>(
        val time: Instant,
        val value: T,
        val sourcePackageName: String?,
    )

    private data class WindowMetrics(
        val windowHours: Long,
        val heartRate: LatestMetricValue<Int>?,
        val spo2: LatestMetricValue<Int>?,
        val steps: Int?,
        val stepsOrigin: LatestMetricValue<Unit>?,
        val preferredSourcePackageName: String?,
    ) {
        val hasAnyMetric: Boolean
            get() = heartRate?.value != null || spo2?.value != null || steps != null

        val sampledAt: Instant?
            get() = listOfNotNull(heartRate?.time, spo2?.time, stepsOrigin?.time).maxOrNull()

        val sourcePackageName: String?
            get() =
                listOfNotNull(
                    heartRate?.sourcePackageName?.let {
                        LatestMetricValue(heartRate.time, Unit, it)
                    },
                    spo2?.sourcePackageName?.let { LatestMetricValue(spo2.time, Unit, it) },
                    stepsOrigin?.sourcePackageName?.let {
                        LatestMetricValue(stepsOrigin.time, Unit, it)
                    },
                ).maxByOrNull { item -> item.time }?.sourcePackageName
                    ?: preferredSourcePackageName?.takeIf { steps != null }

        val primaryHealthSourcePackageName: String?
            get() = heartRate?.sourcePackageName ?: spo2?.sourcePackageName ?: sourcePackageName
    }

    fun runtimeStatus(
        context: Context,
        resolveGrantedPermissions: Boolean = true,
    ): RuntimeStatus {
        val sdkStatus = sdkStatus(context)
        val installed =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                sdkStatus == HealthConnectClient.SDK_AVAILABLE
            } else {
                isPackageInstalled(context, providerPackageName)
            }
        val sdkClientUsable = sdkStatus == HealthConnectClient.SDK_AVAILABLE &&
            sdkClientUsableOnThisDevice()
        val settingsIntentAvailable =
            canResolveIntent(
                context,
                Intent(healthConnectSettingsAction()),
            ) ||
                canResolveIntent(
                    context,
                    Intent("android.health.connect.action.HEALTH_HOME_SETTINGS"),
                ) ||
                packageManager(context).getLaunchIntentForPackage(providerPackageName) != null ||
                installed
        val manageAccessIntentAvailable =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                canResolveIntent(
                    context,
                    Intent("android.health.connect.action.MANAGE_HEALTH_PERMISSIONS").apply {
                        putExtra(Intent.EXTRA_PACKAGE_NAME, context.packageName)
                    },
                )
            } else {
                false
            }
        val permissionRequestAvailable =
            sdkClientUsable && permissionRequestAvailable(context)
        val cached = RuntimePrefs.healthConnectSnapshot(context)
        val grantedPermissions =
            if (resolveGrantedPermissions && sdkClientUsable) {
                runBlocking { grantedPermissions(context) }
            } else {
                emptySet()
            }
        val requestedPermissions = requiredReadPermissions(context)
        val missingPermissions =
            when {
                !sdkClientUsable -> emptyList()
                resolveGrantedPermissions -> (requestedPermissions - grantedPermissions).sorted()
                cached.permissionsGranted || cached.missingPermissions.isNotEmpty() ->
                    cached.missingPermissions
                else -> emptyList()
            }
        val hasAnyReadPermission =
            grantedPermissions.any { permission -> permission in requestedPermissions }
        Log.i(
            logTag,
            "runtimeStatus sdk=$sdkStatus sdkInt=${Build.VERSION.SDK_INT} usable=$sdkClientUsable requestAvailable=$permissionRequestAvailable resolve=$resolveGrantedPermissions requested=${requestedPermissions.sorted()} granted=${grantedPermissions.sorted()} missing=$missingPermissions",
        )
        val manualPermissionMode = installed && settingsIntentAvailable && !sdkClientUsable
        val unsupportedReason =
            when {
                Build.VERSION.SDK_INT < Build.VERSION_CODES.P && installed ->
                    "Health Connect требует Android 9 или новее. На Android SDK ${Build.VERSION.SDK_INT} runtime не поддерживается."
                sdkStatus == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED ->
                    "Health Connect требует установки, обновления или onboarding provider."
                !installed ->
                    "Health Connect provider не установлен."
                !sdkClientUsable ->
                    "Health Connect SDK сейчас недоступен на этом устройстве."
                !permissionRequestAvailable ->
                    "Health Connect runtime доступен, но экран выдачи прав не найден."
                else -> null
            }
        val status =
            RuntimeStatus(
            available = sdkClientUsable,
            installed = installed,
            settingsAvailable = settingsIntentAvailable,
            manageAccessAvailable = manageAccessIntentAvailable,
            permissionsGranted =
                if (!sdkClientUsable) {
                    false
                } else if (resolveGrantedPermissions) {
                    hasAnyReadPermission
                } else {
                    cached.permissionsGranted
                },
            providerUpdateRequired =
                sdkStatus == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED,
            permissionRequestAvailable = permissionRequestAvailable,
            manualPermissionMode = manualPermissionMode,
            unsupportedReason = unsupportedReason,
            missingPermissions = missingPermissions,
        )
        if (resolveGrantedPermissions) {
            RuntimePrefs.storeHealthConnectSnapshot(
                context,
                RuntimePrefs.HealthConnectSnapshot(
                    available = status.available,
                    installed = status.installed,
                    settingsAvailable = status.settingsAvailable,
                    manageAccessAvailable = status.manageAccessAvailable,
                    permissionsGranted = status.permissionsGranted,
                    providerUpdateRequired = status.providerUpdateRequired,
                    missingPermissions = status.missingPermissions,
                ),
            )
        }
        return status
    }

    suspend fun grantedPermissions(context: Context): Set<String> {
        if (sdkStatus(context) != HealthConnectClient.SDK_AVAILABLE ||
            !sdkClientUsableOnThisDevice()
        ) {
            return emptySet()
        }
        return withTimeoutOrNull(2_000L) {
            runCatching {
                client(context).permissionController.getGrantedPermissions()
            }.onFailure {
                Log.e(logTag, "getGrantedPermissions failed", it)
            }.getOrDefault(emptySet())
        } ?: run {
            Log.w(logTag, "getGrantedPermissions timed out.")
            emptySet()
        }
    }

    fun openSettings(context: Context): Boolean {
        val sdkStatus = sdkStatus(context)
        if (sdkStatus == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED) {
            val marketIntent =
                Intent(Intent.ACTION_VIEW).apply {
                    setPackage("com.android.vending")
                    data =
                        Uri.parse(
                            "market://details?id=$providerPackageName&url=healthconnect%3A%2F%2Fonboarding",
                        )
                    putExtra("overlay", true)
                    putExtra("callerId", context.packageName)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            if (canResolveIntent(context, marketIntent)) {
                return startActivitySafely(context, marketIntent)
            }
        }

        val settingsIntent =
            Intent(healthConnectSettingsAction()).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        if (canResolveIntent(context, settingsIntent)) {
            return startActivitySafely(context, settingsIntent)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val fallbackIntent =
                Intent("android.health.connect.action.HEALTH_HOME_SETTINGS").apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            if (canResolveIntent(context, fallbackIntent)) {
                return startActivitySafely(context, fallbackIntent)
            }
        }
        packageManager(context).getLaunchIntentForPackage(providerPackageName)?.let { launchIntent ->
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (startActivitySafely(context, launchIntent)) {
                return true
            }
        }
        if (isPackageInstalled(context, providerPackageName)) {
            val appDetailsIntent =
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$providerPackageName")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            if (canResolveIntent(context, appDetailsIntent)) {
                return startActivitySafely(context, appDetailsIntent)
            }
        }
        return false
    }

    fun openManageAccess(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val manageIntent =
                Intent("android.health.connect.action.MANAGE_HEALTH_PERMISSIONS").apply {
                    putExtra(Intent.EXTRA_PACKAGE_NAME, context.packageName)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            if (canResolveIntent(context, manageIntent)) {
                return startActivitySafely(context, manageIntent)
            }
        }
        return openSettings(context)
    }

    suspend fun collectMetrics(
        context: Context,
        maxLookbackHours: Long = 3,
        expandLookback: Boolean = false,
    ): MetricsPayload {
        val now = Instant.now()
        val cachedSnapshot = RuntimePrefs.healthConnectSnapshot(context)
        val blockedUntil =
            parseIsoInstant(RuntimePrefs.healthConnectRateLimitUntilIso(context))
        if (blockedUntil != null && blockedUntil.isAfter(now)) {
            val message =
                "Health Connect временно ограничил чтение до ${utcIso(blockedUntil)}. Пропускаем повторный sync, чтобы не сжечь quota."
            Log.w(logTag, "collectMetrics skipped by backoff until=${utcIso(blockedUntil)}")
            return MetricsPayload(
                status = "rate_limited",
                message = message,
                sampledAtIso = utcNowIso(),
                samples = emptyList(),
                missingPermissions = cachedSnapshot.missingPermissions,
                heartRate = null,
                spo2 = null,
                steps = null,
                activeCaloriesKcal = null,
                totalCaloriesKcal = null,
                sourcePackageName = null,
                sourceLabel = null,
            )
        }

        RuntimePrefs.markHealthConnectReadAttempt(context)

        return try {
            val runtimeStatus = runtimeStatus(context)
            if (runtimeStatus.providerUpdateRequired) {
                RuntimePrefs.clearHealthConnectRateLimit(context)
                MetricsPayload(
                    status = "unsupported",
                    message =
                        "Health Connect требует установки или обновления. Откройте Health Connect и завершите onboarding.",
                    sampledAtIso = utcNowIso(),
                    samples = emptyList(),
                    missingPermissions = runtimeStatus.missingPermissions,
                    heartRate = null,
                    spo2 = null,
                    steps = null,
                    activeCaloriesKcal = null,
                    totalCaloriesKcal = null,
                    sourcePackageName = null,
                    sourceLabel = null,
                )
            } else if (!runtimeStatus.available) {
                RuntimePrefs.clearHealthConnectRateLimit(context)
                MetricsPayload(
                    status = "unsupported",
                    message =
                        runtimeStatus.unsupportedReason
                            ?: "Health Connect на этом Android недоступен. Для Xiaomi / Redmi / Mi Fitness без него L1-данные не придут.",
                    sampledAtIso = utcNowIso(),
                    samples = emptyList(),
                    missingPermissions = runtimeStatus.missingPermissions,
                    heartRate = null,
                    spo2 = null,
                    steps = null,
                    activeCaloriesKcal = null,
                    totalCaloriesKcal = null,
                    sourcePackageName = null,
                    sourceLabel = null,
                )
            } else {
                val client = client(context)
                val grantedPermissions = grantedPermissions(context)
                val requestedPermissions = requiredReadPermissions(context)
                val missingPermissions =
                    (requestedPermissions - grantedPermissions).sorted()
                val hasAnyReadPermission =
                    grantedPermissions.any { permission -> permission in requestedPermissions }
                val preferredSourcePackageName =
                    RuntimePrefs.healthConnectLastSourcePackageName(context)
                val lookbackWindows =
                    buildLookbackWindows(
                        maxLookbackHours = maxLookbackHours,
                        expandLookback = expandLookback,
                    )

                for (windowHours in lookbackWindows) {
                    val start = now.minus(Duration.ofHours(windowHours))
                    val resolvedWindow =
                        resolveWindowMetrics(
                            client = client,
                            start = start,
                            end = now,
                            grantedPermissions = grantedPermissions,
                            preferredSourcePackageName = preferredSourcePackageName,
                        )

                    if (!resolvedWindow.hasAnyMetric) {
                        Log.i(
                            logTag,
                            "collectMetrics no data in window=${windowHours}h preferredSource=${preferredSourcePackageName ?: "none"}",
                        )
                        continue
                    }

                    val resolvedSourcePackageName = resolvedWindow.primaryHealthSourcePackageName
                    val resolvedSourceLabel =
                        resolvedSourcePackageName?.let { sourceLabel(context, it) }
                    if (!resolvedSourcePackageName.isNullOrBlank()) {
                        RuntimePrefs.storeHealthConnectLastSource(
                            context = context,
                            packageName = resolvedSourcePackageName,
                            label = resolvedSourceLabel,
                        )
                    }

                    val parts = mutableListOf<String>()
                    resolvedWindow.heartRate?.value?.let { parts += "pulse $it bpm" }
                    resolvedWindow.spo2?.value?.let { parts += "SpO2 $it%" }
                    resolvedWindow.steps?.let { parts += "steps $it" }
                    val sourceText =
                        resolvedSourceLabel?.let { " Источник: $it." }
                            ?: preferredSourcePackageName?.let {
                                " Источник сохранён как ${RuntimePrefs.healthConnectLastSourceLabel(context) ?: it}."
                            }
                            ?: " Источник записи в Health Connect не определён."

                    val sampleIso = resolvedWindow.sampledAt?.let(::utcIso) ?: utcNowIso()
                    val samples =
                        healthMetricSamples(
                            context = context,
                            window = resolvedWindow,
                            fallbackIso = sampleIso,
                        )

                    RuntimePrefs.clearHealthConnectRateLimit(context)
                    val payload =
                        MetricsPayload(
                            status = if (missingPermissions.isEmpty()) "ok" else "partial",
                            message =
                                "Health Connect обновил ${parts.joinToString(separator = " · ")}. Окно поиска: последние $windowHours ч.$sourceText",
                            sampledAtIso = sampleIso,
                            samples = samples,
                            missingPermissions = missingPermissions,
                            heartRate = resolvedWindow.heartRate?.value,
                            spo2 = resolvedWindow.spo2?.value,
                            steps = resolvedWindow.steps,
                            activeCaloriesKcal = null,
                            totalCaloriesKcal = null,
                            sourcePackageName = resolvedSourcePackageName,
                            sourceLabel = resolvedSourceLabel,
                        )
                    Log.i(
                        logTag,
                            "collectMetrics success window=${windowHours}h hr=${payload.heartRate} spo2=${payload.spo2} steps=${payload.steps} source=${payload.sourcePackageName} preferredSource=${preferredSourcePackageName ?: "none"}",
                    )
                    return payload
                }

                RuntimePrefs.clearHealthConnectRateLimit(context)
                MetricsPayload(
                    status =
                        if (!hasAnyReadPermission) {
                            "permissions_required"
                        } else if (missingPermissions.isNotEmpty()) {
                            "partial"
                        } else {
                            "partial"
                        },
                    message =
                        if (!hasAnyReadPermission) {
                            "Health Connect найден, но нашему приложению пока не даны все нужные доступы к Heart Rate / Oxygen / Steps."
                        } else if (missingPermissions.isNotEmpty()) {
                            "Health Connect подключён частично. Свежих данных по выданным правам за последние ${lookbackWindows.last()} ч не найдено; не выданы: ${missingPermissions.joinToString()}."
                        } else {
                            "Health Connect доступен, но за последние ${lookbackWindows.last()} ч свежих записей Heart Rate / Oxygen / Steps не найдено."
                        },
                    sampledAtIso = utcNowIso(),
                    samples = emptyList(),
                    missingPermissions = missingPermissions,
                    heartRate = null,
                    spo2 = null,
                    steps = null,
                    activeCaloriesKcal = null,
                    totalCaloriesKcal = null,
                    sourcePackageName = preferredSourcePackageName,
                    sourceLabel = RuntimePrefs.healthConnectLastSourceLabel(context),
                )
            }
        } catch (error: Throwable) {
            if (isRateLimitError(error)) {
                val retryAt = Instant.now().plus(Duration.ofMinutes(rateLimitBackoffMinutes))
                RuntimePrefs.markHealthConnectRateLimited(context, utcIso(retryAt))
                Log.w(
                    logTag,
                    "collectMetrics rate limited until=${utcIso(retryAt)} message=${error.message}",
                )
                MetricsPayload(
                    status = "rate_limited",
                    message =
                        "Health Connect временно ограничил чтение. Следующая автоматическая попытка не раньше ${utcIso(retryAt)}. ${error.message ?: "Rate limit exceeded."}",
                    sampledAtIso = utcNowIso(),
                    samples = emptyList(),
                    missingPermissions = cachedSnapshot.missingPermissions,
                    heartRate = null,
                    spo2 = null,
                    steps = null,
                    activeCaloriesKcal = null,
                    totalCaloriesKcal = null,
                    sourcePackageName = null,
                    sourceLabel = null,
                )
            } else {
                Log.e(logTag, "collectMetrics failed", error)
                throw error
            }
        }
    }

    private suspend fun readWindowMetrics(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        grantedPermissions: Set<String>,
        preferredSourcePackageName: String?,
    ): WindowMetrics {
        val dataOriginFilter = dataOriginFilter(preferredSourcePackageName)
        val heartRate =
            if (HealthPermission.getReadPermission(HeartRateRecord::class) in grantedPermissions) {
                readLatestHeartRate(
                    client = client,
                    start = start,
                    end = end,
                    dataOriginFilter = dataOriginFilter,
                )
            } else {
                null
            }
        val spo2 =
            if (
                HealthPermission.getReadPermission(OxygenSaturationRecord::class) in
                    grantedPermissions
            ) {
                readLatestSpo2(
                    client = client,
                    start = start,
                    end = end,
                    dataOriginFilter = dataOriginFilter,
                )
            } else {
                null
            }
        val steps =
            readStepsAggregate(
                client = client,
                start = start,
                end = end,
                grantedPermissions = grantedPermissions,
                dataOriginFilter = dataOriginFilter,
            )
        val stepsOrigin =
            if (
                steps != null &&
                    HealthPermission.getReadPermission(StepsRecord::class) in grantedPermissions
            ) {
                readLatestStepsOrigin(
                    client = client,
                    start = start,
                    end = end,
                    dataOriginFilter = dataOriginFilter,
                )
            } else {
                null
            }
        return WindowMetrics(
            windowHours = max(1L, Duration.between(start, end).toHours()),
            heartRate = heartRate,
            spo2 = spo2,
            steps = steps,
            stepsOrigin = stepsOrigin,
            preferredSourcePackageName = preferredSourcePackageName,
        )
    }

    private suspend fun resolveWindowMetrics(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        grantedPermissions: Set<String>,
        preferredSourcePackageName: String?,
    ): WindowMetrics {
        val preferredWindow =
            readWindowMetrics(
                client = client,
                start = start,
                end = end,
                grantedPermissions = grantedPermissions,
                preferredSourcePackageName = preferredSourcePackageName,
            )
        if (preferredSourcePackageName == null) {
            return preferredWindow
        }
        val shouldReadAllSources =
            !preferredWindow.hasAnyMetric ||
                preferredWindow.heartRate == null ||
                preferredWindow.spo2 == null ||
                preferredWindow.steps == null
        if (!shouldReadAllSources) {
            return preferredWindow
        }
        val allSourcesWindow =
            readWindowMetrics(
                client = client,
                start = start,
                end = end,
                grantedPermissions = grantedPermissions,
                preferredSourcePackageName = null,
            )
        return WindowMetrics(
            windowHours = preferredWindow.windowHours,
            heartRate = preferredWindow.heartRate ?: allSourcesWindow.heartRate,
            spo2 = preferredWindow.spo2 ?: allSourcesWindow.spo2,
            steps = preferredWindow.steps ?: allSourcesWindow.steps,
            stepsOrigin = preferredWindow.stepsOrigin ?: allSourcesWindow.stepsOrigin,
            preferredSourcePackageName = preferredSourcePackageName,
        )
    }

    private fun healthMetricSamples(
        context: Context,
        window: WindowMetrics,
        fallbackIso: String,
    ): List<Map<String, Any?>> {
        val samples = mutableListOf<Map<String, Any?>>()
        window.heartRate?.let { metric ->
            samples +=
                healthSampleMap(
                    context = context,
                    sampledAtIso = utcIso(metric.time),
                    sourcePackageName = metric.sourcePackageName,
                    heartRate = metric.value,
                    spo2 = null,
                    steps = null,
                )
        }
        window.spo2?.let { metric ->
            samples +=
                healthSampleMap(
                    context = context,
                    sampledAtIso = utcIso(metric.time),
                    sourcePackageName = metric.sourcePackageName,
                    heartRate = null,
                    spo2 = metric.value,
                    steps = null,
                )
        }
        window.steps?.let { value ->
            val sourcePackageName =
                window.stepsOrigin?.sourcePackageName ?: window.sourcePackageName
            samples +=
                healthSampleMap(
                    context = context,
                    sampledAtIso = window.stepsOrigin?.time?.let(::utcIso) ?: fallbackIso,
                    sourcePackageName = sourcePackageName,
                    heartRate = null,
                    spo2 = null,
                    steps = value,
                )
        }
        return samples
    }

    private fun healthSampleMap(
        context: Context,
        sampledAtIso: String,
        sourcePackageName: String?,
        heartRate: Int?,
        spo2: Int?,
        steps: Int?,
    ): Map<String, Any?> {
        val sourceLabel = sourcePackageName?.let { sourceLabel(context, it) }
        return mapOf(
            "sampledAtIso" to sampledAtIso,
            "source" to healthSampleSource(sourcePackageName),
            "heartRate" to heartRate,
            "spo2" to spo2,
            "batteryPct" to null,
            "steps" to steps,
            "activeCaloriesKcal" to null,
            "totalCaloriesKcal" to null,
            "sourcePackageName" to sourcePackageName,
            "sourceLabel" to sourceLabel,
        )
    }

    private fun healthSampleSource(sourcePackageName: String?): String =
        if (sourcePackageName.isNullOrBlank()) {
            "health_connect"
        } else {
            "health_connect:$sourcePackageName"
        }

    private suspend fun readLatestHeartRate(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        dataOriginFilter: Set<DataOrigin>,
    ): LatestMetricValue<Int>? {
        val response =
            client.readRecords(
                ReadRecordsRequest(
                    recordType = HeartRateRecord::class,
                    timeRangeFilter = TimeRangeFilter.between(start, end),
                    dataOriginFilter = dataOriginFilter,
                    ascendingOrder = false,
                    pageSize = 1,
                ),
            )
        val record = response.records.firstOrNull() ?: return null
        val latestSample = record.samples.maxByOrNull { sample -> sample.time } ?: return null
        return LatestMetricValue(
            time = latestSample.time,
            value = latestSample.beatsPerMinute.toInt(),
            sourcePackageName = record.metadata.dataOrigin.packageName,
        )
    }

    private suspend fun readLatestSpo2(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        dataOriginFilter: Set<DataOrigin>,
    ): LatestMetricValue<Int>? {
        val response =
            client.readRecords(
                ReadRecordsRequest(
                    recordType = OxygenSaturationRecord::class,
                    timeRangeFilter = TimeRangeFilter.between(start, end),
                    dataOriginFilter = dataOriginFilter,
                    ascendingOrder = false,
                    pageSize = 1,
                ),
            )
        val record = response.records.firstOrNull() ?: return null
        return LatestMetricValue(
            time = record.time,
            value = record.percentage.value.roundToInt(),
            sourcePackageName = record.metadata.dataOrigin.packageName,
        )
    }

    private suspend fun readLatestStepsOrigin(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        dataOriginFilter: Set<DataOrigin>,
    ): LatestMetricValue<Unit>? {
        val response =
            client.readRecords(
                ReadRecordsRequest(
                    recordType = StepsRecord::class,
                    timeRangeFilter = TimeRangeFilter.between(start, end),
                    dataOriginFilter = dataOriginFilter,
                    ascendingOrder = false,
                    pageSize = 1,
                ),
            )
        val record = response.records.firstOrNull() ?: return null
        return LatestMetricValue(
            time = record.endTime,
            value = Unit,
            sourcePackageName = record.metadata.dataOrigin.packageName,
        )
    }

    private suspend fun readStepsAggregate(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        grantedPermissions: Set<String>,
        dataOriginFilter: Set<DataOrigin>,
    ): Int? {
        if (HealthPermission.getReadPermission(StepsRecord::class) !in grantedPermissions) {
            return null
        }

        val metrics = linkedSetOf<AggregateMetric<*>>(StepsRecord.COUNT_TOTAL)
        val response =
            client.aggregate(
                AggregateRequest(
                    metrics = metrics,
                    timeRangeFilter = TimeRangeFilter.between(start, end),
                    dataOriginFilter = dataOriginFilter,
                ),
            )
        return response[StepsRecord.COUNT_TOTAL]?.toInt()
    }

    private fun sourceLabel(
        context: Context,
        packageName: String,
    ): String {
        if (packageName == "android") {
            return Settings.Global.getString(context.contentResolver, Settings.Global.DEVICE_NAME)
                ?.takeIf { it.isNotBlank() }
                ?: "Телефон"
        }
        return runCatching {
            val appInfo = packageManager(context).getApplicationInfo(packageName, 0)
            packageManager(context).getApplicationLabel(appInfo).toString()
        }.getOrElse { packageName }
    }

    private fun client(context: Context): HealthConnectClient =
        HealthConnectClient.getOrCreate(context, providerPackageName)

    private fun sdkStatus(context: Context): Int {
        return runCatching {
            HealthConnectClient.getSdkStatus(context, providerPackageName)
        }.getOrDefault(HealthConnectClient.SDK_UNAVAILABLE)
    }

    @OptIn(ExperimentalFeatureAvailabilityApi::class)
    private fun backgroundReadAvailable(context: Context): Boolean {
        if (sdkStatus(context) != HealthConnectClient.SDK_AVAILABLE ||
            !sdkClientUsableOnThisDevice()
        ) {
            return false
        }
        return runCatching {
            client(context).features.getFeatureStatus(
                HealthConnectFeatures.FEATURE_READ_HEALTH_DATA_IN_BACKGROUND,
            ) == HealthConnectFeatures.FEATURE_STATUS_AVAILABLE
        }.getOrDefault(false)
    }

    private fun canResolveIntent(
        context: Context,
        intent: Intent,
    ): Boolean {
        return intent.resolveActivity(packageManager(context)) != null
    }

    private fun startActivitySafely(
        context: Context,
        intent: Intent,
    ): Boolean {
        return runCatching {
            context.startActivity(intent)
            true
        }.onFailure {
            Log.w(logTag, "startActivitySafely failed action=${intent.action}", it)
        }.getOrDefault(false)
    }

    private fun isPackageInstalled(
        context: Context,
        packageName: String,
    ): Boolean {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager(context).getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager(context).getPackageInfo(packageName, 0)
            }
            true
        }.getOrDefault(false)
    }

    private fun packageManager(context: Context) = context.packageManager

    private fun healthConnectSettingsAction(): String =
        settingsAction

    private fun sdkClientUsableOnThisDevice(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            return false
        }
        return true
    }

    fun canLaunchPermissionRequest(context: Context): Boolean =
        sdkStatus(context) == HealthConnectClient.SDK_AVAILABLE &&
            sdkClientUsableOnThisDevice() &&
            permissionRequestAvailable(context)

    private fun permissionRequestAvailable(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return true
        }
        return canResolveIntent(
            context,
            Intent(permissionRequestAction).apply {
                setPackage(providerPackageName)
            },
        )
    }

    private fun buildLookbackWindows(
        maxLookbackHours: Long,
        expandLookback: Boolean,
    ): List<Long> {
        val normalizedMax = max(3, maxLookbackHours.toInt()).toLong()
        if (!expandLookback) {
            return listOf(minOf(3L, normalizedMax))
        }
        val windows = linkedSetOf<Long>()
        for (candidate in listOf(3L, 6L, 12L, 24L)) {
            if (candidate <= normalizedMax) {
                windows += candidate
            }
        }
        if (windows.isEmpty() || windows.last() != normalizedMax) {
            windows += normalizedMax
        }
        return windows.toList()
    }

    private fun dataOriginFilter(sourcePackageName: String?): Set<DataOrigin> =
        sourcePackageName
            ?.takeIf { it.isNotBlank() }
            ?.let { setOf(DataOrigin(it)) }
            ?: emptySet()

    private fun parseIsoInstant(value: String?): Instant? =
        value?.takeIf { it.isNotBlank() }?.let { raw ->
            runCatching { Instant.parse(raw) }.getOrNull()
        }

    private fun isRateLimitError(error: Throwable): Boolean {
        val normalized = buildString {
            append(error::class.java.name)
            append(' ')
            append(error.message ?: "")
        }.lowercase()
        return normalized.contains("rate limited") ||
            normalized.contains("rate_limit") ||
            normalized.contains("quota has been exceeded") ||
            normalized.contains("error_rate_limit_exceeded")
    }

    private fun utcIso(instant: Instant): String = instant.toString()

    private fun utcNowIso(): String = utcIso(Instant.now())
}
