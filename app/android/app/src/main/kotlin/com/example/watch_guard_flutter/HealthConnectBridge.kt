package com.example.watch_guard_flutter

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Duration
import java.time.Instant
import kotlin.math.roundToInt
import kotlin.reflect.KClass
import kotlinx.coroutines.runBlocking

object HealthConnectBridge {
    const val providerPackageName = "com.google.android.apps.healthdata"

    val requiredReadPermissions: Set<String> =
        setOf(
            HealthPermission.getReadPermission(HeartRateRecord::class),
            HealthPermission.getReadPermission(OxygenSaturationRecord::class),
            HealthPermission.getReadPermission(StepsRecord::class),
            HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
            HealthPermission.getReadPermission(TotalCaloriesBurnedRecord::class),
        )

    data class RuntimeStatus(
        val available: Boolean,
        val installed: Boolean,
        val settingsAvailable: Boolean,
        val manageAccessAvailable: Boolean,
        val permissionsGranted: Boolean,
        val providerUpdateRequired: Boolean,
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

    fun runtimeStatus(
        context: Context,
        resolveGrantedPermissions: Boolean = true,
    ): RuntimeStatus {
        val sdkStatus = sdkStatus(context)
        val settingsIntentAvailable =
            canResolveIntent(
                context,
                Intent(healthConnectSettingsAction()),
            ) ||
                canResolveIntent(
                    context,
                    Intent("android.health.connect.action.HEALTH_HOME_SETTINGS"),
                )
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
        val cached = RuntimePrefs.healthConnectSnapshot(context)
        val grantedPermissions =
            if (resolveGrantedPermissions && sdkStatus == HealthConnectClient.SDK_AVAILABLE) {
                runBlocking { grantedPermissions(context) }
            } else {
                emptySet()
            }
        val installed =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                sdkStatus == HealthConnectClient.SDK_AVAILABLE
            } else {
                isPackageInstalled(context, providerPackageName)
            }
        val missingPermissions =
            when {
                sdkStatus != HealthConnectClient.SDK_AVAILABLE -> emptyList()
                resolveGrantedPermissions -> (requiredReadPermissions - grantedPermissions).sorted()
                cached.missingPermissions.isNotEmpty() -> cached.missingPermissions
                else -> requiredReadPermissions.sorted()
            }
        val status =
            RuntimeStatus(
            available = sdkStatus == HealthConnectClient.SDK_AVAILABLE,
            installed = installed,
            settingsAvailable = settingsIntentAvailable,
            manageAccessAvailable = manageAccessIntentAvailable,
            permissionsGranted =
                if (sdkStatus != HealthConnectClient.SDK_AVAILABLE) {
                    false
                } else if (resolveGrantedPermissions) {
                    missingPermissions.isEmpty()
                } else {
                    cached.permissionsGranted
                },
            providerUpdateRequired =
                sdkStatus == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED,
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
        if (sdkStatus(context) != HealthConnectClient.SDK_AVAILABLE) {
            return emptySet()
        }
        return runCatching {
            client(context).permissionController.getGrantedPermissions()
        }.getOrDefault(emptySet())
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
                context.startActivity(marketIntent)
                return true
            }
        }

        val settingsIntent =
            Intent(healthConnectSettingsAction()).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        if (canResolveIntent(context, settingsIntent)) {
            context.startActivity(settingsIntent)
            return true
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val fallbackIntent =
                Intent("android.health.connect.action.HEALTH_HOME_SETTINGS").apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            if (canResolveIntent(context, fallbackIntent)) {
                context.startActivity(fallbackIntent)
                return true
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
                context.startActivity(manageIntent)
                return true
            }
        }
        return openSettings(context)
    }

    suspend fun collectMetrics(
        context: Context,
        lookbackHours: Long = 48,
        aggregateHours: Long = 24,
    ): MetricsPayload {
        val runtimeStatus = runtimeStatus(context)
        if (runtimeStatus.providerUpdateRequired) {
            return MetricsPayload(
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
        }
        if (!runtimeStatus.available) {
            return MetricsPayload(
                status = "unsupported",
                message =
                    "Health Connect на этом Android недоступен. Для Xiaomi / Redmi / Mi Fitness без него L1-данные не придут.",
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
        }

        val client = client(context)
        val grantedPermissions = grantedPermissions(context)
        val missingPermissions =
            (requiredReadPermissions - grantedPermissions).sorted()

        val now = Instant.now()
        val vitalsStart = now.minus(Duration.ofHours(lookbackHours))
        val activityStart = now.minus(Duration.ofHours(aggregateHours))

        val heartRate =
            if (HealthPermission.getReadPermission(HeartRateRecord::class) in grantedPermissions) {
                readLatestHeartRate(client, vitalsStart, now)
            } else {
                null
            }
        val spo2 =
            if (HealthPermission.getReadPermission(OxygenSaturationRecord::class) in grantedPermissions) {
                readLatestSpo2(client, vitalsStart, now)
            } else {
                null
            }

        val (stepsValue, activeCaloriesValue, totalCaloriesValue) =
            readAggregates(
                client = client,
                start = activityStart,
                end = now,
                grantedPermissions = grantedPermissions,
            )

        val stepsOrigin =
            if (HealthPermission.getReadPermission(StepsRecord::class) in grantedPermissions) {
                readLatestStepsOrigin(client, activityStart, now)
            } else {
                null
            }
        val activeCaloriesOrigin =
            if (
                HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in
                    grantedPermissions
            ) {
                readLatestCaloriesOrigin<ActiveCaloriesBurnedRecord>(
                    client = client,
                    recordType = ActiveCaloriesBurnedRecord::class,
                    start = activityStart,
                    end = now,
                )
            } else {
                null
            }
        val totalCaloriesOrigin =
            if (
                HealthPermission.getReadPermission(TotalCaloriesBurnedRecord::class) in
                    grantedPermissions
            ) {
                readLatestCaloriesOrigin<TotalCaloriesBurnedRecord>(
                    client = client,
                    recordType = TotalCaloriesBurnedRecord::class,
                    start = activityStart,
                    end = now,
                )
            } else {
                null
            }

        val latestOrigin =
            listOfNotNull(
                heartRate?.sourcePackageName?.let { LatestMetricValue(heartRate.time, Unit, it) },
                spo2?.sourcePackageName?.let { LatestMetricValue(spo2.time, Unit, it) },
                stepsOrigin?.sourcePackageName?.let { LatestMetricValue(stepsOrigin.time, Unit, it) },
                activeCaloriesOrigin?.sourcePackageName?.let {
                    LatestMetricValue(
                        activeCaloriesOrigin.time,
                        Unit,
                        it,
                    )
                },
                totalCaloriesOrigin?.sourcePackageName?.let {
                    LatestMetricValue(
                        totalCaloriesOrigin.time,
                        Unit,
                        it,
                    )
                },
            ).maxByOrNull { item -> item.time }

        val latestSourcePackageName = latestOrigin?.sourcePackageName
        val latestSourceLabel =
            latestSourcePackageName?.let { sourceLabel(context, it) }

        val sampledAt =
            listOfNotNull(
                heartRate?.time,
                spo2?.time,
                stepsOrigin?.time,
                activeCaloriesOrigin?.time,
                totalCaloriesOrigin?.time,
            ).maxOrNull()

        val hasAnyMetric =
            heartRate?.value != null ||
                spo2?.value != null ||
                stepsValue != null ||
                activeCaloriesValue != null ||
                totalCaloriesValue != null

        if (!hasAnyMetric) {
            return MetricsPayload(
                status =
                    if (missingPermissions.isNotEmpty()) {
                        "permissions_required"
                    } else {
                        "partial"
                    },
                message =
                    if (missingPermissions.isNotEmpty()) {
                        "Health Connect найден, но нашему приложению пока не даны все нужные доступы к Heart Rate / Oxygen / Steps / Calories."
                    } else {
                        "Health Connect доступен, но свежих записей Heart Rate / Oxygen / Steps / Calories не найдено."
                    },
                sampledAtIso = utcNowIso(),
                samples = emptyList(),
                missingPermissions = missingPermissions,
                heartRate = null,
                spo2 = null,
                steps = null,
                activeCaloriesKcal = null,
                totalCaloriesKcal = null,
                sourcePackageName = latestSourcePackageName,
                sourceLabel = latestSourceLabel,
            )
        }

        val parts = mutableListOf<String>()
        heartRate?.value?.let { parts += "pulse $it bpm" }
        spo2?.value?.let { parts += "SpO2 $it%" }
        stepsValue?.let { parts += "steps $it" }
        totalCaloriesValue?.let { parts += "total $it kcal" }
        if (totalCaloriesValue == null) {
            activeCaloriesValue?.let { parts += "active $it kcal" }
        }
        val sourceText =
            latestSourceLabel?.let { " Источник: $it." }
                ?: " Источник записи в Health Connect не определён."

        val sampleIso = sampledAt?.let(::utcIso) ?: utcNowIso()
        val sample =
            mapOf(
                "sampledAtIso" to sampleIso,
                "source" to
                    if (latestSourcePackageName.isNullOrBlank()) {
                        "health_connect"
                    } else {
                        "health_connect:$latestSourcePackageName"
                    },
                "heartRate" to heartRate?.value,
                "spo2" to spo2?.value,
                "batteryPct" to null,
                "steps" to stepsValue,
                "activeCaloriesKcal" to activeCaloriesValue,
                "totalCaloriesKcal" to totalCaloriesValue,
                "sourcePackageName" to latestSourcePackageName,
                "sourceLabel" to latestSourceLabel,
            )

        return MetricsPayload(
            status = if (missingPermissions.isEmpty()) "ok" else "partial",
            message = "Health Connect обновил ${parts.joinToString(separator = " · ")}.$sourceText",
            sampledAtIso = sampleIso,
            samples = listOf(sample),
            missingPermissions = missingPermissions,
            heartRate = heartRate?.value,
            spo2 = spo2?.value,
            steps = stepsValue,
            activeCaloriesKcal = activeCaloriesValue,
            totalCaloriesKcal = totalCaloriesValue,
            sourcePackageName = latestSourcePackageName,
            sourceLabel = latestSourceLabel,
        )
    }

    private suspend fun readLatestHeartRate(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
    ): LatestMetricValue<Int>? {
        var pageToken: String? = null
        var latest: LatestMetricValue<Int>? = null
        do {
            val response =
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = HeartRateRecord::class,
                        timeRangeFilter = TimeRangeFilter.between(start, end),
                        pageToken = pageToken,
                        pageSize = 200,
                    ),
                )
            for (record in response.records) {
                for (sample in record.samples) {
                    val next =
                        LatestMetricValue(
                            time = sample.time,
                            value = sample.beatsPerMinute.toInt(),
                            sourcePackageName = record.metadata.dataOrigin.packageName,
                        )
                    if (latest == null || next.time.isAfter(latest.time)) {
                        latest = next
                    }
                }
            }
            pageToken = response.pageToken
        } while (pageToken != null)
        return latest
    }

    private suspend fun readLatestSpo2(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
    ): LatestMetricValue<Int>? {
        var pageToken: String? = null
        var latest: LatestMetricValue<Int>? = null
        do {
            val response =
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = OxygenSaturationRecord::class,
                        timeRangeFilter = TimeRangeFilter.between(start, end),
                        pageToken = pageToken,
                        pageSize = 200,
                    ),
                )
            for (record in response.records) {
                val next =
                    LatestMetricValue(
                        time = record.time,
                        value = record.percentage.value.roundToInt(),
                        sourcePackageName = record.metadata.dataOrigin.packageName,
                    )
                if (latest == null || next.time.isAfter(latest.time)) {
                    latest = next
                }
            }
            pageToken = response.pageToken
        } while (pageToken != null)
        return latest
    }

    private suspend fun readLatestStepsOrigin(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
    ): LatestMetricValue<Unit>? {
        var pageToken: String? = null
        var latest: LatestMetricValue<Unit>? = null
        do {
            val response =
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = StepsRecord::class,
                        timeRangeFilter = TimeRangeFilter.between(start, end),
                        pageToken = pageToken,
                        pageSize = 200,
                    ),
                )
            for (record in response.records) {
                val next =
                    LatestMetricValue(
                        time = record.endTime,
                        value = Unit,
                        sourcePackageName = record.metadata.dataOrigin.packageName,
                    )
                if (latest == null || next.time.isAfter(latest.time)) {
                    latest = next
                }
            }
            pageToken = response.pageToken
        } while (pageToken != null)
        return latest
    }

    private suspend fun <T : Record> readLatestCaloriesOrigin(
        client: HealthConnectClient,
        recordType: KClass<T>,
        start: Instant,
        end: Instant,
    ): LatestMetricValue<Unit>? {
        var pageToken: String? = null
        var latest: LatestMetricValue<Unit>? = null
        do {
            val response =
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = recordType,
                        timeRangeFilter = TimeRangeFilter.between(start, end),
                        pageToken = pageToken,
                        pageSize = 200,
                    ),
                )
            for (record in response.records) {
                val endTime =
                    when (record) {
                        is ActiveCaloriesBurnedRecord -> record.endTime
                        is TotalCaloriesBurnedRecord -> record.endTime
                        else -> null
                    } ?: continue
                val sourcePackageName =
                    when (record) {
                        is ActiveCaloriesBurnedRecord -> record.metadata.dataOrigin.packageName
                        is TotalCaloriesBurnedRecord -> record.metadata.dataOrigin.packageName
                        else -> null
                    }
                val next =
                    LatestMetricValue(
                        time = endTime,
                        value = Unit,
                        sourcePackageName = sourcePackageName,
                    )
                if (latest == null || next.time.isAfter(latest.time)) {
                    latest = next
                }
            }
            pageToken = response.pageToken
        } while (pageToken != null)
        return latest
    }

    private suspend fun readAggregates(
        client: HealthConnectClient,
        start: Instant,
        end: Instant,
        grantedPermissions: Set<String>,
    ): Triple<Int?, Int?, Int?> {
        val metrics = linkedSetOf<Any>()
        if (HealthPermission.getReadPermission(StepsRecord::class) in grantedPermissions) {
            metrics += StepsRecord.COUNT_TOTAL
        }
        if (
            HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in
                grantedPermissions
        ) {
            metrics += ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL
        }
        if (
            HealthPermission.getReadPermission(TotalCaloriesBurnedRecord::class) in
                grantedPermissions
        ) {
            metrics += TotalCaloriesBurnedRecord.ENERGY_TOTAL
        }
        if (metrics.isEmpty()) {
            return Triple(null, null, null)
        }

        val response =
            client.aggregate(
                AggregateRequest(
                    metrics = metrics as Set<Nothing>,
                    timeRangeFilter = TimeRangeFilter.between(start, end),
                ),
            )
        val steps = (response[StepsRecord.COUNT_TOTAL] as? Long)?.toInt()
        val activeCalories =
            response[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]
                ?.inKilocalories
                ?.roundToInt()
        val totalCalories =
            response[TotalCaloriesBurnedRecord.ENERGY_TOTAL]
                ?.inKilocalories
                ?.roundToInt()
        return Triple(steps, activeCalories, totalCalories)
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
            HealthConnectClient.sdkStatus(context, providerPackageName)
        }.getOrDefault(HealthConnectClient.SDK_UNAVAILABLE)
    }

    private fun canResolveIntent(
        context: Context,
        intent: Intent,
    ): Boolean {
        return intent.resolveActivity(packageManager(context)) != null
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
        "androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"

    private fun utcIso(instant: Instant): String = instant.toString()

    private fun utcNowIso(): String = utcIso(Instant.now())
}
