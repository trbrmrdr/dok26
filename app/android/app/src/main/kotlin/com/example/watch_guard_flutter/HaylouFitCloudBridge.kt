package com.example.watch_guard_flutter

import android.app.Application
import android.content.Context
import android.os.Handler
import android.os.Looper
import com.topstep.fitcloud.sdk.connector.FcConnectorState
import com.topstep.fitcloud.sdk.v2.FcSDK
import com.topstep.fitcloud.sdk.v2.model.data.FcSyncData
import com.topstep.fitcloud.sdk.v2.model.data.FcSyncDataType
import com.topstep.wearkit.base.ProcessLifecycleObserver
import io.flutter.plugin.common.MethodChannel
import io.reactivex.rxjava3.core.Observable
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

object HaylouFitCloudBridge {
    private const val SOURCE_PACKAGE = "com.topstep.wearkit.fitcloud"
    private const val SOURCE_LABEL = "Haylou FitCloud SDK"
    private const val DEFAULT_USER_ID = "watch_guard_haylou"
    private const val DEFAULT_AGE = 25
    private const val DEFAULT_HEIGHT_CM = 182f
    private const val DEFAULT_WEIGHT_KG = 76.2f

    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private val lifecycleObserver = object : ProcessLifecycleObserver {
        override fun isForeground(): Boolean = true

        override fun isForeground(recentlyTimeMillis: Long): Boolean = true

        override fun observeIsForeground(): Observable<Boolean> = Observable.just(true)
    }

    @Volatile
    private var sdkInstance: FcSDK? = null

    fun collectMetrics(
        context: Context,
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        val application = context.applicationContext as? Application
        if (application == null) {
            result.success(
                response(
                    status = "error",
                    message = "Haylou FitCloud SDK не получил Android Application context.",
                ),
            )
            return
        }

        val sdk = try {
            ensureSdk(application)
        } catch (error: Throwable) {
            result.success(
                response(
                    status = "error",
                    message = "Haylou FitCloud SDK не инициализировался: ${error.message ?: error.javaClass.simpleName}.",
                ),
            )
            return
        }

        executor.execute {
            val safeTimeoutMs = timeoutMs.coerceAtLeast(8000L)
            val samples = mutableListOf<Map<String, Any?>>()
            val messageParts = mutableListOf<String>()
            var batteryPct: Int? = null
            var latestHeartRate: Int? = null
            var latestSpo2: Int? = null
            var latestSteps: Int? = null
            var latestActiveCaloriesKcal: Int? = null
            var latestTotalCaloriesKcal: Int? = null
            var sampledAtIso = nowIso()

            try {
                val connector = sdk.connector
                connector.close()
                connector.connect(
                    address = address,
                    userId = DEFAULT_USER_ID,
                    bindOrLogin = false,
                    sex = true,
                    age = DEFAULT_AGE,
                    height = DEFAULT_HEIGHT_CM,
                    weight = DEFAULT_WEIGHT_KG,
                )
                connector
                    .observerConnectorState()
                    .filter { state -> state == FcConnectorState.CONNECTED }
                    .timeout(safeTimeoutMs, TimeUnit.MILLISECONDS)
                    .blockingFirst()

                runCatching {
                    sdk.batteryAbility
                        .requestBattery()
                        .timeout(3000L, TimeUnit.MILLISECONDS)
                        .blockingGet()
                }.onSuccess { battery ->
                    batteryPct = battery.percentage
                    samples += metricSample(
                        sampledAtIso = nowIso(),
                        source = "fitcloud_battery",
                        batteryPct = battery.percentage,
                    )
                }.onFailure { error ->
                    messageParts += "battery недоступен: ${shortError(error)}"
                }

                runCatching {
                    connector.settingsFeature()
                        .requestLatestHealthData()
                        .timeout(5000L, TimeUnit.MILLISECONDS)
                        .blockingGet()
                }.onSuccess { latest ->
                    val latestIso = nowIso()
                    if (latest.heartRate > 0) {
                        latestHeartRate = latest.heartRate
                    }
                    if (latest.oxygen > 0) {
                        latestSpo2 = latest.oxygen
                    }
                    if (latest.heartRate > 0 || latest.oxygen > 0) {
                        sampledAtIso = latestIso
                        samples += metricSample(
                            sampledAtIso = latestIso,
                            source = "fitcloud_latest_health",
                            heartRate = latest.heartRate.takeIf { it > 0 },
                            spo2 = latest.oxygen.takeIf { it > 0 },
                        )
                    }
                }.onFailure { error ->
                    messageParts += "latest health недоступен: ${shortError(error)}"
                }

                runCatching {
                    connector.dataFeature()
                        .syncData()
                        .timeout(safeTimeoutMs, TimeUnit.MILLISECONDS)
                        .blockingForEach { syncData ->
                            collectSyncData(syncData, samples).let { summary ->
                                if (summary.sampledAtIso != null) {
                                    sampledAtIso = summary.sampledAtIso
                                }
                                latestHeartRate = summary.heartRate ?: latestHeartRate
                                latestSpo2 = summary.spo2 ?: latestSpo2
                                latestSteps = summary.steps ?: latestSteps
                                latestActiveCaloriesKcal =
                                    summary.activeCaloriesKcal ?: latestActiveCaloriesKcal
                                latestTotalCaloriesKcal =
                                    summary.totalCaloriesKcal ?: latestTotalCaloriesKcal
                            }
                        }
                }.onFailure { error ->
                    messageParts += "history sync недоступен: ${shortError(error)}"
                }

                connector.close()

                val hasMetrics = samples.any { sampleHasMetric(it) } ||
                    batteryPct != null ||
                    latestHeartRate != null ||
                    latestSpo2 != null ||
                    latestSteps != null
                val status = if (hasMetrics) "ok" else "partial"
                val message = if (hasMetrics) {
                    "Haylou FitCloud SDK вернул ${samples.size} sample(s)."
                } else {
                    val suffix = if (messageParts.isEmpty()) {
                        "SDK подключился, но не вернул пригодных health samples."
                    } else {
                        messageParts.joinToString("; ")
                    }
                    "Haylou FitCloud SDK подключился, но данные не получены: $suffix"
                }
                postSuccess(
                    result,
                    response(
                        status = status,
                        message = message,
                        samples = samples,
                        sampledAtIso = sampledAtIso,
                        batteryPct = batteryPct,
                        heartRate = latestHeartRate,
                        spo2 = latestSpo2,
                        steps = latestSteps,
                        activeCaloriesKcal = latestActiveCaloriesKcal,
                        totalCaloriesKcal = latestTotalCaloriesKcal,
                    ),
                )
            } catch (error: Throwable) {
                runCatching { sdk.connector.close() }
                val reason = shortError(error)
                postSuccess(
                    result,
                    response(
                        status = "failed",
                        message = "Haylou FitCloud SDK не смог подключиться или пройти auth/sync: $reason.",
                        samples = samples,
                        sampledAtIso = sampledAtIso,
                        batteryPct = batteryPct,
                        heartRate = latestHeartRate,
                        spo2 = latestSpo2,
                        steps = latestSteps,
                        activeCaloriesKcal = latestActiveCaloriesKcal,
                        totalCaloriesKcal = latestTotalCaloriesKcal,
                    ),
                )
            }
        }
    }

    private fun ensureSdk(application: Application): FcSDK {
        return sdkInstance ?: synchronized(this) {
            sdkInstance ?: FcSDK
                .Builder(
                    application = application,
                    processLifecycleObserver = lifecycleObserver,
                )
                .setTestStrictMode(false)
                .build()
                .also { sdk ->
                    sdk.connector
                    sdkInstance = sdk
                }
        }
    }

    private data class SyncSummary(
        val sampledAtIso: String? = null,
        val heartRate: Int? = null,
        val spo2: Int? = null,
        val steps: Int? = null,
        val activeCaloriesKcal: Int? = null,
        val totalCaloriesKcal: Int? = null,
    )

    private fun collectSyncData(
        syncData: FcSyncData,
        samples: MutableList<Map<String, Any?>>,
    ): SyncSummary {
        var sampledAtIso: String? = null
        var latestHeartRate: Int? = null
        var latestSpo2: Int? = null
        var latestSteps: Int? = null
        var latestActiveCaloriesKcal: Int? = null
        var latestTotalCaloriesKcal: Int? = null

        when (syncData.type) {
            FcSyncDataType.HEART_RATE -> {
                syncData.toHeartRate()?.forEach { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestHeartRate = item.heartRate.takeIf { it > 0 } ?: latestHeartRate
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:heart_rate",
                        heartRate = item.heartRate.takeIf { it > 0 },
                    )
                }
            }

            FcSyncDataType.HEART_RATE_MEASURE -> {
                syncData.toHeartRateMeasure()?.forEach { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestHeartRate = item.heartRate.takeIf { it > 0 } ?: latestHeartRate
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:heart_rate_measure",
                        heartRate = item.heartRate.takeIf { it > 0 },
                    )
                }
            }

            FcSyncDataType.OXYGEN -> {
                syncData.toOxygen()?.forEach { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestSpo2 = item.oxygen.takeIf { it > 0 } ?: latestSpo2
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:oxygen",
                        spo2 = item.oxygen.takeIf { it > 0 },
                    )
                }
            }

            FcSyncDataType.OXYGEN_MEASURE -> {
                syncData.toOxygenMeasure()?.forEach { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestSpo2 = item.oxygen.takeIf { it > 0 } ?: latestSpo2
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:oxygen_measure",
                        spo2 = item.oxygen.takeIf { it > 0 },
                    )
                }
            }

            FcSyncDataType.STEP -> {
                syncData.toStep()?.forEach { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestSteps = item.step.takeIf { it > 0 } ?: latestSteps
                    val caloriesKcal = item.calories.roundToInt().takeIf { it > 0 }
                    latestActiveCaloriesKcal = caloriesKcal ?: latestActiveCaloriesKcal
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:step",
                        steps = item.step.takeIf { it > 0 },
                        activeCaloriesKcal = caloriesKcal,
                    )
                }
            }

            FcSyncDataType.TODAY_TOTAL_DATA -> {
                syncData.toTodayTotal()?.let { item ->
                    val iso = isoFromEpochMillis(item.timestamp)
                    sampledAtIso = iso
                    latestSteps = item.step.takeIf { it > 0 } ?: latestSteps
                    latestHeartRate = item.heartRate.takeIf { it > 0 } ?: latestHeartRate
                    val totalCalories = (item.calorie / 1000.0f)
                        .roundToInt()
                        .takeIf { it > 0 }
                    latestTotalCaloriesKcal = totalCalories ?: latestTotalCaloriesKcal
                    samples += metricSample(
                        sampledAtIso = iso,
                        source = "fitcloud_sync:today_total",
                        heartRate = item.heartRate.takeIf { it > 0 },
                        steps = item.step.takeIf { it > 0 },
                        totalCaloriesKcal = totalCalories,
                    )
                }
            }
        }

        return SyncSummary(
            sampledAtIso = sampledAtIso,
            heartRate = latestHeartRate,
            spo2 = latestSpo2,
            steps = latestSteps,
            activeCaloriesKcal = latestActiveCaloriesKcal,
            totalCaloriesKcal = latestTotalCaloriesKcal,
        )
    }

    private fun metricSample(
        sampledAtIso: String,
        source: String,
        heartRate: Int? = null,
        spo2: Int? = null,
        batteryPct: Int? = null,
        steps: Int? = null,
        activeCaloriesKcal: Int? = null,
        totalCaloriesKcal: Int? = null,
    ): Map<String, Any?> {
        return mapOf(
            "sampledAtIso" to sampledAtIso,
            "source" to source,
            "heartRate" to heartRate,
            "spo2" to spo2,
            "batteryPct" to batteryPct,
            "steps" to steps,
            "activeCaloriesKcal" to activeCaloriesKcal,
            "totalCaloriesKcal" to totalCaloriesKcal,
            "sourcePackageName" to SOURCE_PACKAGE,
            "sourceLabel" to SOURCE_LABEL,
        )
    }

    private fun response(
        status: String,
        message: String,
        samples: List<Map<String, Any?>> = emptyList(),
        sampledAtIso: String = nowIso(),
        batteryPct: Int? = null,
        heartRate: Int? = null,
        spo2: Int? = null,
        steps: Int? = null,
        activeCaloriesKcal: Int? = null,
        totalCaloriesKcal: Int? = null,
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "message" to message,
            "device" to null,
            "services" to emptyList<Map<String, Any?>>(),
            "samples" to samples,
            "missingPermissions" to emptyList<String>(),
            "sampledAtIso" to sampledAtIso,
            "batteryPct" to batteryPct,
            "heartRate" to heartRate,
            "spo2" to spo2,
            "steps" to steps,
            "activeCaloriesKcal" to activeCaloriesKcal,
            "totalCaloriesKcal" to totalCaloriesKcal,
            "sourcePackageName" to SOURCE_PACKAGE,
            "sourceLabel" to SOURCE_LABEL,
            "hasBatteryService" to false,
            "hasHeartRateService" to false,
            "hasPulseOxService" to false,
        )
    }

    private fun postSuccess(result: MethodChannel.Result, value: Map<String, Any?>) {
        mainHandler.post { result.success(value) }
    }

    private fun sampleHasMetric(sample: Map<String, Any?>): Boolean {
        return sample["heartRate"] != null ||
            sample["spo2"] != null ||
            sample["batteryPct"] != null ||
            sample["steps"] != null ||
            sample["activeCaloriesKcal"] != null ||
            sample["totalCaloriesKcal"] != null
    }

    private fun shortError(error: Throwable): String {
        return error.message?.takeIf { it.isNotBlank() } ?: error.javaClass.simpleName
    }

    private fun nowIso(): String = isoFromEpochMillis(System.currentTimeMillis())

    private fun isoFromEpochMillis(epochMillis: Long): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date(epochMillis))
    }
}
