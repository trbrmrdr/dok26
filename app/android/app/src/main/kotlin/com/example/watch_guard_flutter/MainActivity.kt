package com.example.watch_guard_flutter

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothGattService
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import androidx.health.connect.client.PermissionController
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.LinkedHashMap
import java.util.Locale
import java.text.SimpleDateFormat
import java.util.Date
import java.util.TimeZone
import kotlin.math.roundToInt
import kotlinx.coroutines.runBlocking

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "watch_guard_flutter/device_scan"
        private const val HEALTH_LOG_TAG = "WG_HC"
        private const val PERMISSION_LOG_TAG = "WG_PERM"
        private const val REQUEST_BLE_PERMISSIONS = 24018
        private const val REQUEST_HEALTH_CONNECT_PERMISSIONS = 24019
        private const val STANDARD_BATTERY_SERVICE_UUID = "0000180f-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_BATTERY_LEVEL_UUID = "00002a19-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_HEART_RATE_SERVICE_UUID = "0000180d-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_HEART_RATE_MEASUREMENT_UUID = "00002a37-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_PLX_SERVICE_UUID = "00001822-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_PLX_SPOT_CHECK_UUID = "00002a5e-0000-1000-8000-00805f9b34fb"
        private const val STANDARD_PLX_CONTINUOUS_UUID = "00002a5f-0000-1000-8000-00805f9b34fb"
        private const val CCCD_UUID = "00002902-0000-1000-8000-00805f9b34fb"
        private val PRIORITY_VENDOR_SERVICE_UUIDS = setOf(
            "0000fee0-0000-1000-8000-00805f9b34fb",
            "0000fee1-0000-1000-8000-00805f9b34fb",
            "0000fee7-0000-1000-8000-00805f9b34fb",
            "0000fee8-0000-1000-8000-00805f9b34fb",
            "0000fee9-0000-1000-8000-00805f9b34fb",
            "0000feea-0000-1000-8000-00805f9b34fb",
            "0000ff01-0000-1000-8000-00805f9b34fb",
            "0000ff02-0000-1000-8000-00805f9b34fb",
            "0000ff03-0000-1000-8000-00805f9b34fb",
            "0000ff06-0000-1000-8000-00805f9b34fb",
            "0000ff0d-0000-1000-8000-00805f9b34fb",
            "0000ff11-0000-1000-8000-00805f9b34fb",
            "0000ffd0-0000-1000-8000-00805f9b34fb",
            "0000ffd1-0000-1000-8000-00805f9b34fb",
            "0000ffd2-0000-1000-8000-00805f9b34fb",
            "0000ffd3-0000-1000-8000-00805f9b34fb",
            "0000ffa0-0000-1000-8000-00805f9b34fb",
            "0000ffa1-0000-1000-8000-00805f9b34fb",
            "0000ffa2-0000-1000-8000-00805f9b34fb",
            "0000ffa5-0000-1000-8000-00805f9b34fb",
            "0000ffb0-0000-1000-8000-00805f9b34fb",
            "0000ffb1-0000-1000-8000-00805f9b34fb",
            "0000fe95-0000-1000-8000-00805f9b34fb",
            "0000feb1-0000-1000-8000-00805f9b34fb",
            "0000feb3-0000-1000-8000-00805f9b34fb",
            "0000feb7-0000-1000-8000-00805f9b34fb",
            "0000feb8-0000-1000-8000-00805f9b34fb",
            "0000feb9-0000-1000-8000-00805f9b34fb",
            "0000feba-0000-1000-8000-00805f9b34fb",
            "0000febb-0000-1000-8000-00805f9b34fb",
            "0000febc-0000-1000-8000-00805f9b34fb",
            "0000fef5-0000-1000-8000-00805f9b34fb",
            "0000fef6-0000-1000-8000-00805f9b34fb",
            "0000fefd-0000-1000-8000-00805f9b34fb",
            "6e400001-b5a3-f393-e0a9-e50e24dcca9e",
            "00001530-1212-efde-1523-785feabcd123",
            "0000fff0-0000-1000-8000-00805f9b34fb",
            "0000fff1-0000-1000-8000-00805f9b34fb",
            "0000fff2-0000-1000-8000-00805f9b34fb",
            "0000fff3-0000-1000-8000-00805f9b34fb",
            "0000fff4-0000-1000-8000-00805f9b34fb",
            "0000fff5-0000-1000-8000-00805f9b34fb",
            "0000fff6-0000-1000-8000-00805f9b34fb",
        )
        private val PRIORITY_VENDOR_CHARACTERISTIC_UUIDS = setOf(
            "0000ff01-0000-1000-8000-00805f9b34fb",
            "0000ff02-0000-1000-8000-00805f9b34fb",
            "0000ff03-0000-1000-8000-00805f9b34fb",
            "0000ff04-0000-1000-8000-00805f9b34fb",
            "0000ff05-0000-1000-8000-00805f9b34fb",
            "0000ff06-0000-1000-8000-00805f9b34fb",
            "0000ff0d-0000-1000-8000-00805f9b34fb",
            "0000ff11-0000-1000-8000-00805f9b34fb",
            "0000ffd1-0000-1000-8000-00805f9b34fb",
            "0000ffd2-0000-1000-8000-00805f9b34fb",
            "0000ffd3-0000-1000-8000-00805f9b34fb",
            "0000ffa1-0000-1000-8000-00805f9b34fb",
            "0000ffa2-0000-1000-8000-00805f9b34fb",
            "0000ffa3-0000-1000-8000-00805f9b34fb",
            "0000ffa5-0000-1000-8000-00805f9b34fb",
            "0000ffa6-0000-1000-8000-00805f9b34fb",
            "0000ffb1-0000-1000-8000-00805f9b34fb",
            "0000ffb2-0000-1000-8000-00805f9b34fb",
            "0000ffb3-0000-1000-8000-00805f9b34fb",
            "0000fe95-0000-1000-8000-00805f9b34fb",
            "0000feb1-0000-1000-8000-00805f9b34fb",
            "0000feb3-0000-1000-8000-00805f9b34fb",
            "6e400002-b5a3-f393-e0a9-e50e24dcca9e",
            "6e400003-b5a3-f393-e0a9-e50e24dcca9e",
            "00001531-1212-efde-1523-785feabcd123",
            "00001532-1212-efde-1523-785feabcd123",
            "0000fff1-0000-1000-8000-00805f9b34fb",
            "0000fff2-0000-1000-8000-00805f9b34fb",
            "0000fff3-0000-1000-8000-00805f9b34fb",
            "0000fff4-0000-1000-8000-00805f9b34fb",
            "0000fff5-0000-1000-8000-00805f9b34fb",
            "0000fff6-0000-1000-8000-00805f9b34fb",
        )
    }

    private data class PulseOxMeasurement(
        val spo2: Int?,
        val pulseRate: Int?,
    )

    private data class BleMetricsSessionState(
        val address: String,
        var batteryPct: Int? = null,
        var heartRate: Int? = null,
        var spo2: Int? = null,
        val samples: MutableList<Map<String, Any?>> = mutableListOf(),
        val vendorReadIds: MutableSet<String> = linkedSetOf(),
        val vendorNotificationIds: MutableSet<String> = linkedSetOf(),
        var services: List<Map<String, Any?>> = emptyList(),
        var hasBatteryService: Boolean = false,
        var hasHeartRateService: Boolean = false,
        var hasPulseOxService: Boolean = false,
        var batteryAttempted: Boolean = false,
        var heartAttempted: Boolean = false,
        var heartNotificationArmed: Boolean = false,
        var pulseOxAttempted: Boolean = false,
        var pulseOxNotificationArmed: Boolean = false,
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPermissionAction: String? = null
    private var pendingPermissionAddress: String? = null
    private var activeScanResult: MethodChannel.Result? = null
    private var activePairResult: MethodChannel.Result? = null
    private var activePairAddress: String? = null
    private var pairTimeoutMs: Long = 15000L
    private var activeSessionResult: MethodChannel.Result? = null
    private var activeSessionAddress: String? = null
    private var sessionTimeoutMs: Long = 20000L
    private var activeMetricsResult: MethodChannel.Result? = null
    private var activeMetricsAddress: String? = null
    private var metricsTimeoutMs: Long = 12000L
    private var activeSystemMetricsResult: MethodChannel.Result? = null
    private var pendingHealthConnectPermissionResult: MethodChannel.Result? = null
    private var systemMetricsTimeoutMs: Long = 6000L
    private var activeGatt: BluetoothGatt? = null
    private var activeGattCallback: BluetoothGattCallback? = null
    private var activeMetricsGatt: BluetoothGatt? = null
    private var activeMetricsCallback: BluetoothGattCallback? = null
    private var activeSensorManager: SensorManager? = null
    private var activeSystemSensorListener: SensorEventListener? = null
    private var activeScanner: BluetoothLeScanner? = null
    private var activeCallback: ScanCallback? = null
    private var activeTimeoutMs: Long = 8000L
    private var scanTimeoutRunnable: Runnable? = null
    private var pairTimeoutRunnable: Runnable? = null
    private var sessionTimeoutRunnable: Runnable? = null
    private var metricsTimeoutRunnable: Runnable? = null
    private var systemMetricsTimeoutRunnable: Runnable? = null
    private val discovered = LinkedHashMap<String, Map<String, Any?>>()
    private var bondReceiverRegistered = false
    private var activeMetricsState: BleMetricsSessionState? = null
    private val healthConnectPermissionContract =
        PermissionController.createRequestPermissionResultContract(
            HealthConnectBridge.providerPackageName,
        )

    private val bondReceiver = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != BluetoothDevice.ACTION_BOND_STATE_CHANGED) {
                return
            }

            val device = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
            } ?: return

            val address = device.address ?: return
            if (address != activePairAddress) {
                return
            }

            val bondState = intent.getIntExtra(BluetoothDevice.EXTRA_BOND_STATE, BluetoothDevice.BOND_NONE)
            val previousState =
                intent.getIntExtra(BluetoothDevice.EXTRA_PREVIOUS_BOND_STATE, BluetoothDevice.BOND_NONE)

            when (bondState) {
                BluetoothDevice.BOND_BONDED -> {
                    finishPairing(
                        status = "paired",
                        message = "Pairing завершён. Устройство спарено с телефоном.",
                        address = address,
                    )
                }

                BluetoothDevice.BOND_NONE -> {
                    if (previousState == BluetoothDevice.BOND_BONDING) {
                        finishPairing(
                            status = "failed",
                            message = "Pairing не завершился. Android вернул состояние BOND_NONE.",
                            address = address,
                        )
                    }
                }
            }
        }
    }

    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        RuntimePrefs.healthConnectSnapshot(this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).setMethodCallHandler(::handleMethodCall)
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scanBleDevices" -> {
                if (activeScanResult != null || pendingPermissionResult != null) {
                    result.error(
                        "scan_in_progress",
                        "BLE-скан уже выполняется. Дождитесь завершения текущего запроса.",
                        null,
                    )
                    return
                }

                activeTimeoutMs = (call.argument<Int>("timeoutMs") ?: 8000).toLong()
                startScanRequest(result)
            }

            "openBluetoothSettings" -> {
                startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                result.success(true)
            }

            "inspectRuntime" -> {
                resolveRuntimeSnapshotAsync(
                    result,
                    resolveHealthConnectPermissions = true,
                )
            }

            "inspectRuntimeLightweight" -> {
                result.success(lightweightRuntimeSnapshot())
            }

            "consumeBootRecoverySignal" -> {
                result.success(RuntimePrefs.consumeBootRecoverySignal(this))
            }

            "startBackgroundRuntime" -> {
                val reason = call.argument<String>("reason").orEmpty().ifBlank { "flutter" }
                RuntimeForegroundService.start(this, reason)
                result.success(lightweightRuntimeSnapshot())
            }

            "stopBackgroundRuntime" -> {
                RuntimeForegroundService.stop(this)
                result.success(true)
            }

            "requestRuntimePermission" -> {
                val permissionId = call.argument<String>("permissionId")
                if (permissionId.isNullOrBlank()) {
                    Log.w(PERMISSION_LOG_TAG, "requestRuntimePermission ignored: empty permissionId")
                    result.success(lightweightRuntimeSnapshot())
                    return
                }

                Log.i(PERMISSION_LOG_TAG, "requestRuntimePermission requested permissionId=$permissionId")
                when (permissionId) {
                    "android.bluetooth" -> requestBlePermissionsOnly(result)
                    "android.activity" -> requestActivityRecognitionPermission(result)
                    "android.body_sensors" -> requestBodySensorsPermission(result)
                    "android.health_connect" -> requestHealthConnectPermission(result)
                    "android.notifications" -> requestNotificationPermission(result)
                    else -> result.success(lightweightRuntimeSnapshot())
                }
            }

            "openAppSettings" -> {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                        data = android.net.Uri.fromParts("package", packageName, null)
                    },
                )
                result.success(true)
            }

            "openInstallUnknownAppsSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startActivity(
                        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                            data = android.net.Uri.parse("package:$packageName")
                        },
                    )
                } else {
                    startActivity(
                        Intent(Settings.ACTION_SECURITY_SETTINGS),
                    )
                }
                result.success(true)
            }

            "openDownloadedApkInstaller" -> {
                val fileName = call.argument<String>("fileName")?.trim().orEmpty()
                result.success(openDownloadedApkInstaller(fileName))
            }

            "hasDownloadedApk" -> {
                val fileName = call.argument<String>("fileName")?.trim().orEmpty()
                result.success(AppUpdateApkFiles.hasDownloadedApk(this, fileName))
            }

            "deleteDownloadedApk" -> {
                val fileName = call.argument<String>("fileName")?.trim().orEmpty()
                result.success(AppUpdateApkFiles.deleteDownloadedApk(this, fileName))
            }

            "openLocationSettings" -> {
                startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                result.success(true)
            }

            "openHealthConnectSettings" -> {
                result.success(HealthConnectBridge.openSettings(this))
            }

            "openHealthConnectManageAccess" -> {
                result.success(HealthConnectBridge.openManageAccess(this))
            }

            "showLocalNotification" -> {
                val title = call.argument<String>("title").orEmpty()
                val body = call.argument<String>("body").orEmpty()
                val notificationId = call.argument<Int>("notificationId")
                result.success(
                    AndroidNotificationHelper.showNotification(
                        context = this,
                        title = title.ifBlank { "Watch Guard" },
                        body = body.ifBlank { "Новое событие клиента." },
                        notificationId =
                            notificationId
                                ?: ((System.currentTimeMillis() / 1000L) % Int.MAX_VALUE).toInt(),
                        ),
                )
            }

            "showProgressNotification" -> {
                val title = call.argument<String>("title").orEmpty()
                val body = call.argument<String>("body").orEmpty()
                val notificationId = call.argument<Int>("notificationId")
                    ?: ((System.currentTimeMillis() / 1000L) % Int.MAX_VALUE).toInt()
                val progress = call.argument<Int>("progress") ?: 0
                val indeterminate = call.argument<Boolean>("indeterminate") ?: false
                val ongoing = call.argument<Boolean>("ongoing") ?: true
                result.success(
                    AndroidNotificationHelper.showProgressNotification(
                        context = this,
                        title = title.ifBlank { "Watch Guard update" },
                        body = body.ifBlank { "Загрузка обновления..." },
                        notificationId = notificationId,
                        progress = progress,
                        indeterminate = indeterminate,
                        ongoing = ongoing,
                    ),
                )
            }

            "cancelNotification" -> {
                val notificationId = call.argument<Int>("notificationId")
                if (notificationId != null) {
                    AndroidNotificationHelper.cancelNotification(this, notificationId)
                }
                result.success(true)
            }

            "probeBleDevice" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.success(null)
                    return
                }

                result.success(probeBleDevice(address))
            }

            "pairBleDevice" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.success(
                        pairResponse(
                            status = "error",
                            message = "Для pairing нужен MAC-адрес устройства.",
                        ),
                    )
                    return
                }

                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 15000).toLong()
                startPairRequest(address, timeoutMs, result)
            }

            "openBleSession" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.success(
                        sessionResponse(
                            status = "error",
                            message = "Для BLE-сессии нужен MAC-адрес устройства.",
                        ),
                    )
                    return
                }

                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 20000).toLong()
                startSessionRequest(address, timeoutMs, result)
            }

            "collectBleMetrics" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.success(
                        metricsResponse(
                            status = "error",
                            message = "Для BLE metrics нужен MAC-адрес устройства.",
                        ),
                    )
                    return
                }

                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 12000).toLong()
                startMetricsRequest(address, timeoutMs, result)
            }

            "collectHaylouFitCloudMetrics" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.success(
                        metricsResponse(
                            status = "error",
                            message = "Для Haylou/FitCloud SDK sync нужен MAC-адрес устройства.",
                        ),
                    )
                    return
                }

                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 25000).toLong()
                startHaylouFitCloudMetricsRequest(address, timeoutMs, result)
            }

            "collectSystemHealthMetrics" -> {
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 6000).toLong()
                val maxLookbackHours = (call.argument<Int>("maxLookbackHours") ?: 3).toLong()
                val expandLookback = call.argument<Boolean>("expandLookback") == true
                startSystemMetricsRequest(
                    timeoutMs = timeoutMs,
                    maxLookbackHours = maxLookbackHours,
                    expandLookback = expandLookback,
                    result = result,
                )
            }

            else -> result.notImplemented()
        }
    }

    private fun requestBlePermissionsOnly(result: MethodChannel.Result) {
        val missingPermissions = missingBlePermissions()
        Log.i(
            PERMISSION_LOG_TAG,
            "requestBlePermissionsOnly missing=$missingPermissions",
        )
        if (missingPermissions.isEmpty()) {
            result.success(runtimeSnapshot())
            return
        }

        pendingPermissionResult = result
        pendingPermissionAction = "request_only:android.bluetooth"
        ActivityCompat.requestPermissions(
            this,
            missingPermissions.toTypedArray(),
            REQUEST_BLE_PERMISSIONS,
        )
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        Log.i(
            PERMISSION_LOG_TAG,
            "requestNotificationPermission sdk=${Build.VERSION.SDK_INT} granted=${AndroidNotificationHelper.notificationPermissionGranted(this)} enabled=${AndroidNotificationHelper.notificationsEnabled(this)}",
        )
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(runtimeSnapshot())
            return
        }

        if (ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(runtimeSnapshot())
            return
        }

        pendingPermissionResult = result
        pendingPermissionAction = "request_only:android.notifications"
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_BLE_PERMISSIONS,
        )
    }

    private fun requestBodySensorsPermission(result: MethodChannel.Result) {
        Log.i(
            PERMISSION_LOG_TAG,
            "requestBodySensorsPermission sdk=${Build.VERSION.SDK_INT} missing=${missingBodySensorPermissions()}",
        )
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(runtimeSnapshot())
            return
        }

        val missingPermissions = missingBodySensorPermissions()
        if (missingPermissions.isEmpty()) {
            result.success(runtimeSnapshot())
            return
        }

        pendingPermissionResult = result
        pendingPermissionAction = "request_only:android.body_sensors"
        ActivityCompat.requestPermissions(
            this,
            missingPermissions.toTypedArray(),
            REQUEST_BLE_PERMISSIONS,
        )
    }

    private fun requestActivityRecognitionPermission(result: MethodChannel.Result) {
        Log.i(
            PERMISSION_LOG_TAG,
            "requestActivityRecognitionPermission sdk=${Build.VERSION.SDK_INT} missing=${missingActivityRecognitionPermissions()}",
        )
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(runtimeSnapshot())
            return
        }

        if (missingActivityRecognitionPermissions().isEmpty()) {
            result.success(runtimeSnapshot())
            return
        }

        pendingPermissionResult = result
        pendingPermissionAction = "request_only:android.activity"
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
            REQUEST_BLE_PERMISSIONS,
        )
    }

    private fun requestHealthConnectPermission(result: MethodChannel.Result) {
        val healthConnectStatus =
            HealthConnectBridge.runtimeStatus(
                this,
                resolveGrantedPermissions = true,
            )
        if (!healthConnectStatus.available) {
            Log.w(
                PERMISSION_LOG_TAG,
                "requestHealthConnectPermission skipped: available=false updateRequired=${healthConnectStatus.providerUpdateRequired}",
            )
            Log.i(
                HEALTH_LOG_TAG,
                "requestHealthConnectPermission skipped because provider is not available yet. updateRequired=${healthConnectStatus.providerUpdateRequired}",
            )
            resolveRuntimeSnapshotAsync(
                result,
                resolveHealthConnectPermissions = true,
            )
            return
        }
        if (!healthConnectStatus.permissionRequestAvailable) {
            Log.w(
                PERMISSION_LOG_TAG,
                "requestHealthConnectPermission redirected to settings: requestAvailable=false manualMode=${healthConnectStatus.manualPermissionMode} reason=${healthConnectStatus.unsupportedReason}",
            )
            HealthConnectBridge.openSettings(this)
            resolveRuntimeSnapshotAsync(
                result,
                resolveHealthConnectPermissions = true,
            )
            return
        }
        if (healthConnectStatus.permissionsGranted &&
            healthConnectStatus.missingPermissions.isEmpty()
        ) {
            resolveRuntimeSnapshotAsync(
                result,
                resolveHealthConnectPermissions = true,
            )
            return
        }
        if (pendingHealthConnectPermissionResult != null) {
            Log.w(PERMISSION_LOG_TAG, "requestHealthConnectPermission ignored: request already in progress")
            result.error(
                "health_connect_permissions_in_progress",
                "Запрос разрешений Health Connect уже открыт. Дождитесь завершения текущего диалога.",
                null,
            )
            return
        }
        pendingHealthConnectPermissionResult = result
        runCatching {
            val requestedPermissions =
                healthConnectStatus.missingPermissions
                    .ifEmpty { HealthConnectBridge.requiredReadPermissions(this).toList() }
                    .toSet()
            Log.i(
                HEALTH_LOG_TAG,
                "requestHealthConnectPermission launching requested=${requestedPermissions.sorted()} missing=${healthConnectStatus.missingPermissions}",
            )
            @Suppress("DEPRECATION")
            startActivityForResult(
                healthConnectPermissionContract.createIntent(
                    this,
                    requestedPermissions,
                ),
                REQUEST_HEALTH_CONNECT_PERMISSIONS,
            )
        }.onFailure {
            pendingHealthConnectPermissionResult = null
            result.error(
                "health_connect_permissions_launch_failed",
                "Не удалось открыть системный экран Health Connect: ${it.message ?: it}",
                null,
            )
        }
    }

    private fun completeHealthConnectPermissionRequest() {
        val result = pendingHealthConnectPermissionResult ?: return
        pendingHealthConnectPermissionResult = null
        Log.i(HEALTH_LOG_TAG, "requestHealthConnectPermission returned from system UI")
        resolveRuntimeSnapshotAsync(
            result,
            resolveHealthConnectPermissions = true,
        )
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_HEALTH_CONNECT_PERMISSIONS) {
            return
        }
        mainHandler.postDelayed(
            {
                completeHealthConnectPermissionRequest()
            },
            250L,
        )
    }

    private fun resolveRuntimeSnapshotAsync(
        result: MethodChannel.Result,
        resolveHealthConnectPermissions: Boolean,
    ) {
        if (!resolveHealthConnectPermissions) {
            result.success(lightweightRuntimeSnapshot())
            return
        }

        Thread {
            val snapshot =
                runCatching {
                    runtimeSnapshot(resolveHealthConnectPermissions = true)
                }.getOrElse {
                    lightweightRuntimeSnapshot()
                }
            mainHandler.post {
                result.success(snapshot)
            }
        }.start()
    }

    private fun startPairRequest(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        if (activePairResult != null || pendingPermissionAction == "pair") {
            result.error(
                "pair_in_progress",
                "Pairing уже выполняется. Дождитесь завершения текущего запроса.",
                null,
            )
            return
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        pairResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    pairResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (!adapter.isEnabled) {
            result.success(
                pairResponse(
                    status = "bluetooth_disabled",
                    message = "Bluetooth выключен. Включите его и повторите pairing.",
                ),
            )
            return
        }

        val missingPermissions = missingBlePermissions()
        if (missingPermissions.isNotEmpty()) {
            pendingPermissionResult = result
            pendingPermissionAction = "pair"
            pendingPermissionAddress = address
            pairTimeoutMs = timeoutMs
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        beginPairing(address, timeoutMs, result)
    }

    private fun startSessionRequest(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        if (activeSessionResult != null || pendingPermissionAction == "session") {
            result.error(
                "session_in_progress",
                "BLE-сессия уже выполняется. Дождитесь завершения текущего запроса.",
                null,
            )
            return
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        sessionResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    sessionResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (!adapter.isEnabled) {
            result.success(
                sessionResponse(
                    status = "bluetooth_disabled",
                    message = "Bluetooth выключен. Включите его и повторите BLE-сессию.",
                ),
            )
            return
        }

        val missingPermissions = missingBlePermissions()
        if (missingPermissions.isNotEmpty()) {
            pendingPermissionResult = result
            pendingPermissionAction = "session"
            pendingPermissionAddress = address
            sessionTimeoutMs = timeoutMs
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        beginBleSession(address, timeoutMs, result)
    }

    private fun startMetricsRequest(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        if (activeMetricsResult != null || pendingPermissionAction == "metrics") {
            result.error(
                "metrics_in_progress",
                "BLE metrics уже собираются. Дождитесь завершения текущего запроса.",
                null,
            )
            return
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        metricsResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    metricsResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (!adapter.isEnabled) {
            result.success(
                metricsResponse(
                    status = "bluetooth_disabled",
                    message = "Bluetooth выключен. Включите его и повторите сбор metrics.",
                ),
            )
            return
        }

        val missingPermissions = missingBlePermissions()
        if (missingPermissions.isNotEmpty()) {
            pendingPermissionResult = result
            pendingPermissionAction = "metrics"
            pendingPermissionAddress = address
            metricsTimeoutMs = timeoutMs
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        beginBleMetricsCollection(address, timeoutMs, result)
    }

    private fun startHaylouFitCloudMetricsRequest(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        if (pendingPermissionAction == "haylou_fitcloud_metrics") {
            result.error(
                "haylou_fitcloud_metrics_in_progress",
                "Haylou/FitCloud SDK sync уже выполняется. Дождитесь завершения текущего запроса.",
                null,
            )
            return
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        metricsResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    metricsResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (!adapter.isEnabled) {
            result.success(
                metricsResponse(
                    status = "bluetooth_disabled",
                    message = "Bluetooth выключен. Включите его и повторите Haylou/FitCloud SDK sync.",
                ),
            )
            return
        }

        val missingPermissions = missingBlePermissions()
        if (missingPermissions.isNotEmpty()) {
            pendingPermissionResult = result
            pendingPermissionAction = "haylou_fitcloud_metrics"
            pendingPermissionAddress = address
            metricsTimeoutMs = timeoutMs
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        beginHaylouFitCloudMetricsCollection(address, timeoutMs, result)
    }

    private fun startSystemMetricsRequest(
        timeoutMs: Long,
        maxLookbackHours: Long,
        expandLookback: Boolean,
        result: MethodChannel.Result,
    ) {
        if (activeSystemMetricsResult != null) {
            result.error(
                "system_metrics_in_progress",
                "Системный L1 collector уже собирает metrics. Дождитесь завершения текущего запроса.",
                null,
            )
            return
        }
        beginSystemMetricsCollection(
            timeoutMs = timeoutMs,
            maxLookbackHours = maxLookbackHours,
            expandLookback = expandLookback,
            result = result,
        )
    }

    private fun beginSystemMetricsCollection(
        timeoutMs: Long,
        maxLookbackHours: Long,
        expandLookback: Boolean,
        result: MethodChannel.Result,
    ) {
        activeSystemMetricsResult = result
        Thread {
            val response =
                runCatching {
                    runBlocking {
                        HealthConnectBridge.collectMetrics(
                            context = this@MainActivity,
                            maxLookbackHours = maxLookbackHours,
                            expandLookback = expandLookback,
                        )
                    }.toChannelMap()
                }.getOrElse { error ->
                    metricsResponse(
                        status = "error",
                        message =
                            "Health Connect collector завершился с ошибкой: ${error.message ?: error}",
                    )
                }
            mainHandler.post {
                val activeResult = activeSystemMetricsResult ?: return@post
                activeSystemMetricsResult = null
                activeResult.success(response)
            }
        }.start()
    }

    private fun finishSystemMetricsCollection(
        status: String,
        message: String,
        sampledAtIso: String,
        heartRate: Int?,
    ) {
        systemMetricsTimeoutRunnable?.let(mainHandler::removeCallbacks)
        systemMetricsTimeoutRunnable = null

        val result = activeSystemMetricsResult ?: run {
            cleanupSystemMetricsListener()
            return
        }
        activeSystemMetricsResult = null
        cleanupSystemMetricsListener()

        val samples =
            if (heartRate == null) {
                emptyList()
            } else {
                listOf(
                    mapOf(
                        "sampledAtIso" to sampledAtIso,
                        "source" to "android_system_sensor",
                        "heartRate" to heartRate,
                        "spo2" to null,
                        "batteryPct" to null,
                    ),
                )
            }

        result.success(
            metricsResponse(
                status = status,
                message = message,
                samples = samples,
                sampledAtIso = sampledAtIso,
                heartRate = heartRate,
            ),
        )
    }

    private fun cleanupSystemMetricsListener() {
        val sensorManager = activeSensorManager
        val listener = activeSystemSensorListener
        if (sensorManager != null && listener != null) {
            runCatching { sensorManager.unregisterListener(listener) }
        }
        activeSensorManager = null
        activeSystemSensorListener = null
    }

    private fun startScanRequest(result: MethodChannel.Result) {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        response(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    response(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (!adapter.isEnabled) {
            result.success(
                response(
                    status = "bluetooth_disabled",
                    message = "Bluetooth выключен. Включите его и повторите сканирование.",
                ),
            )
            return
        }

        val missingPermissions = missingBlePermissions()
        if (missingPermissions.isNotEmpty()) {
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                REQUEST_BLE_PERMISSIONS,
            )
            return
        }

        beginBleScan(result, adapter)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_BLE_PERMISSIONS) {
            return
        }

        val result = pendingPermissionResult ?: run {
            Log.w(
                PERMISSION_LOG_TAG,
                "onRequestPermissionsResult received without pendingPermissionResult permissions=${permissions.toList()}",
            )
            return
        }
        pendingPermissionResult = null
        val action = pendingPermissionAction
        val address = pendingPermissionAddress
        pendingPermissionAction = null
        pendingPermissionAddress = null

        val denied = permissions.filterIndexed { index, _ ->
            grantResults.getOrNull(index) != PackageManager.PERMISSION_GRANTED
        }
        val resultSummary =
            permissions.mapIndexed { index, permission ->
                "$permission=${grantResults.getOrNull(index) ?: Int.MIN_VALUE}"
            }
        Log.i(
            PERMISSION_LOG_TAG,
            "onRequestPermissionsResult action=$action denied=$denied results=$resultSummary",
        )

        if (action?.startsWith("request_only:") == true) {
            result.success(runtimeSnapshot())
            return
        }

        if (denied.isNotEmpty()) {
            result.success(
                when (action) {
                    "pair" -> pairResponse(
                        status = "permissions_required",
                        message = "Android не дал системные BLE-разрешения. Повторите pairing после выдачи доступа.",
                        missingPermissions = denied,
                    )

                    "session" -> sessionResponse(
                        status = "permissions_required",
                        message = "Android не дал системные BLE-разрешения. Повторите BLE-сессию после выдачи доступа.",
                        missingPermissions = denied,
                    )

                    "metrics" -> metricsResponse(
                        status = "permissions_required",
                        message = "Android не дал системные BLE-разрешения. Повторите сбор metrics после выдачи доступа.",
                        missingPermissions = denied,
                    )

                    "haylou_fitcloud_metrics" -> metricsResponse(
                        status = "permissions_required",
                        message = "Android не дал системные BLE-разрешения. Повторите Haylou/FitCloud SDK sync после выдачи доступа.",
                        missingPermissions = denied,
                    )

                    "system_metrics" -> metricsResponse(
                        status = "permissions_required",
                        message = "Android не дал доступ к body sensors. Повторите сбор L1 после выдачи разрешения.",
                        missingPermissions = denied,
                    )

                    else -> response(
                        status = "permissions_required",
                        message = "Android не дал системные BLE-разрешения. Повторите сканирование после выдачи доступа.",
                        missingPermissions = denied,
                    )
                },
            )
            return
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        response(
                            status = "error",
                            message = "BluetoothManager недоступен после выдачи разрешений.",
                        ),
                    )
                    return
                }

        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    response(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        if (action == "pair" && !address.isNullOrBlank()) {
            beginPairing(address, pairTimeoutMs, result)
        } else if (action == "session" && !address.isNullOrBlank()) {
            beginBleSession(address, sessionTimeoutMs, result)
        } else if (action == "metrics" && !address.isNullOrBlank()) {
            beginBleMetricsCollection(address, metricsTimeoutMs, result)
        } else if (action == "haylou_fitcloud_metrics" && !address.isNullOrBlank()) {
            beginHaylouFitCloudMetricsCollection(address, metricsTimeoutMs, result)
        } else if (action == "system_metrics") {
            beginSystemMetricsCollection(
                timeoutMs = systemMetricsTimeoutMs,
                maxLookbackHours = 24,
                expandLookback = true,
                result = result,
            )
        } else {
            beginBleScan(result, adapter)
        }
    }

    @SuppressLint("MissingPermission")
    private fun beginBleScan(
        result: MethodChannel.Result,
        adapter: BluetoothAdapter,
    ) {
        val scanner = adapter.bluetoothLeScanner
            ?: run {
                result.success(
                    response(
                        status = "unsupported",
                        message = "BLE scanner недоступен на этом устройстве.",
                    ),
                )
                return
            }

        activeScanResult = result
        activeScanner = scanner
        discovered.clear()

        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, scanResult: ScanResult) {
                rememberScanResult(scanResult)
            }

            override fun onBatchScanResults(results: MutableList<ScanResult>) {
                results.forEach(::rememberScanResult)
            }

            override fun onScanFailed(errorCode: Int) {
                finishBleScan(
                    status = "error",
                    message = "BLE-скан завершился с ошибкой Android: $errorCode",
                )
            }
        }
        activeCallback = callback

        scanner.startScan(
            null,
            ScanSettings.Builder()
                .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                .build(),
            callback,
        )

        scanTimeoutRunnable = Runnable {
            finishBleScan(
                status = "ok",
                message = if (discovered.isEmpty()) {
                    "Сканирование завершено. Реальные устройства рядом не найдены."
                } else {
                    "Сканирование завершено. Найдено устройств: ${discovered.size}."
                },
            )
        }
        mainHandler.postDelayed(scanTimeoutRunnable!!, activeTimeoutMs)
    }

    @SuppressLint("MissingPermission")
    private fun rememberScanResult(scanResult: ScanResult) {
        val device = scanResult.device
        val address = device.address ?: return
        val name = runCatching { device.name ?: "" }.getOrDefault("")
        val connectable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            scanResult.isConnectable
        } else {
            null
        }

        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val connectedAddresses = connectedGattAddresses(bluetoothManager)
        val bondedAddresses = bondedAddresses(bluetoothManager?.adapter)

        discovered[address] = mapOf(
            "deviceId" to address,
            "name" to name,
            "address" to address,
            "rssi" to scanResult.rssi,
            "isConnectable" to connectable,
            "isBonded" to bondedAddresses.contains(address),
            "isConnected" to connectedAddresses.contains(address),
            "platform" to "android",
            "source" to "android_ble_scan",
            "seenAtIso" to utcNowIso(),
        )
    }

    @SuppressLint("MissingPermission")
    private fun probeBleDevice(address: String): Map<String, Any?>? {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: return null
        val adapter = bluetoothManager.adapter ?: return null
        val remoteDevice = runCatching { adapter.getRemoteDevice(address) }.getOrNull()

        val name = if (hasBluetoothConnectPermission()) {
            runCatching { remoteDevice?.name ?: "" }.getOrDefault("")
        } else {
            ""
        }

        return mapOf(
            "deviceId" to address,
            "name" to name,
            "address" to address,
            "rssi" to null,
            "isConnectable" to null,
            "isBonded" to bondedAddresses(adapter).contains(address),
            "isConnected" to connectedGattAddresses(bluetoothManager).contains(address),
            "platform" to "android",
            "source" to "android_ble_probe",
            "seenAtIso" to utcNowIso(),
        )
    }

    @SuppressLint("MissingPermission")
    private fun beginPairing(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        pairResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }
        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    pairResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        val remoteDevice = runCatching { adapter.getRemoteDevice(address) }.getOrNull()
            ?: run {
                result.success(
                    pairResponse(
                        status = "error",
                        message = "Не удалось получить BluetoothDevice по адресу $address.",
                    ),
                )
                return
            }

        if (remoteDevice.bondState == BluetoothDevice.BOND_BONDED) {
            result.success(
                pairResponse(
                    status = "already_bonded",
                    message = "Устройство уже спарено с телефоном.",
                    device = probeBleDevice(address),
                ),
            )
            return
        }

        activePairResult = result
        activePairAddress = address
        pairTimeoutMs = timeoutMs
        ensureBondReceiver()

        val started = runCatching { remoteDevice.createBond() }.getOrDefault(false)
        if (!started) {
            cleanupPairing()
            result.success(
                pairResponse(
                    status = "failed",
                    message = "Android не смог запустить createBond().",
                    device = probeBleDevice(address),
                ),
            )
            return
        }

        pairTimeoutRunnable = Runnable {
            if (activePairAddress == address) {
                finishPairing(
                    status = "timeout",
                    message = "Pairing не завершился за отведённое время.",
                    address = address,
                )
            }
        }
        mainHandler.postDelayed(pairTimeoutRunnable!!, timeoutMs)
    }

    @SuppressLint("MissingPermission")
    private fun beginBleSession(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        sessionResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }
        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    sessionResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        val remoteDevice = runCatching { adapter.getRemoteDevice(address) }.getOrNull()
            ?: run {
                result.success(
                    sessionResponse(
                        status = "error",
                        message = "Не удалось получить BluetoothDevice по адресу $address.",
                    ),
                )
                return
            }

        closeActiveGatt()

        activeSessionResult = result
        activeSessionAddress = address
        sessionTimeoutMs = timeoutMs

        val callback = object : BluetoothGattCallback() {
            override fun onConnectionStateChange(
                gatt: BluetoothGatt,
                status: Int,
                newState: Int,
            ) {
                when {
                    status != BluetoothGatt.GATT_SUCCESS -> {
                        finishBleSession(
                            status = "failed",
                            message = "Android вернул ошибку GATT: status=$status, state=$newState.",
                            gatt = gatt,
                            keepSessionOpen = false,
                        )
                    }

                    newState == BluetoothProfile.STATE_CONNECTED -> {
                        val discoverStarted = runCatching { gatt.discoverServices() }.getOrDefault(false)
                        if (!discoverStarted) {
                            finishBleSession(
                                status = "failed",
                                message = "Соединение установлено, но discoverServices() не стартовал.",
                                gatt = gatt,
                                keepSessionOpen = false,
                            )
                        }
                    }

                    newState == BluetoothProfile.STATE_DISCONNECTED -> {
                        finishBleSession(
                            status = "disconnected",
                            message = "BLE-сессия разорвалась до получения inventory сервисов.",
                            gatt = gatt,
                            keepSessionOpen = false,
                        )
                    }
                }
            }

            override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    finishBleSession(
                        status = "failed",
                        message = "discoverServices() завершился ошибкой Android: $status.",
                        gatt = gatt,
                        keepSessionOpen = false,
                    )
                    return
                }

                val services = gatt.services
                val serviceCount = services.size
                val characteristicCount =
                    services.sumOf { service -> service.characteristics.size }

                finishBleSession(
                    status = "connected",
                    message = "BLE-сессия прошла успешно: найдено $serviceCount services и $characteristicCount characteristics.",
                    gatt = gatt,
                    keepSessionOpen = false,
                )
            }
        }

        activeGattCallback = callback
        activeGatt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            remoteDevice.connectGatt(this, false, callback, BluetoothDevice.TRANSPORT_LE)
        } else {
            remoteDevice.connectGatt(this, false, callback)
        }

        if (activeGatt == null) {
            activeGattCallback = null
            activeSessionResult = null
            activeSessionAddress = null
            result.success(
                sessionResponse(
                    status = "failed",
                    message = "Android не смог открыть BLE GATT-сессию.",
                    device = probeBleDevice(address),
                ),
            )
            return
        }

        sessionTimeoutRunnable = Runnable {
            if (activeSessionAddress == address) {
                finishBleSession(
                    status = "timeout",
                    message = "BLE-сессия не успела получить inventory сервисов за отведённое время.",
                    gatt = activeGatt,
                    keepSessionOpen = false,
                )
            }
        }
        mainHandler.postDelayed(sessionTimeoutRunnable!!, timeoutMs)
    }

    @SuppressLint("MissingPermission")
    private fun finishBleSession(
        status: String,
        message: String,
        gatt: BluetoothGatt?,
        keepSessionOpen: Boolean,
    ) {
        sessionTimeoutRunnable?.let(mainHandler::removeCallbacks)
        sessionTimeoutRunnable = null

        val result = activeSessionResult ?: run {
            if (!keepSessionOpen) {
                runCatching { gatt?.disconnect() }
                runCatching { gatt?.close() }
                if (activeGatt == gatt) {
                    activeGatt = null
                    activeGattCallback = null
                }
            }
            return
        }

        val address = activeSessionAddress ?: gatt?.device?.address.orEmpty()
        val serviceMaps = gatt?.services?.map(::gattServiceMap) ?: emptyList()
        val device = if (address.isBlank()) null else probeBleDevice(address)

        activeSessionResult = null
        activeSessionAddress = null

        if (!keepSessionOpen) {
            runCatching { gatt?.disconnect() }
            runCatching { gatt?.close() }
            activeGatt = null
            activeGattCallback = null
        }

        result.success(
            sessionResponse(
                status = status,
                message = message,
                device = device,
                services = serviceMaps,
            ),
        )
    }

    @SuppressLint("MissingPermission")
    private fun finishBleScan(
        status: String,
        message: String,
    ) {
        scanTimeoutRunnable?.let(mainHandler::removeCallbacks)
        scanTimeoutRunnable = null

        activeCallback?.let { callback ->
            runCatching { activeScanner?.stopScan(callback) }
        }

        activeCallback = null
        activeScanner = null

        val result = activeScanResult ?: return
        activeScanResult = null

        result.success(
            response(
                status = status,
                message = message,
                devices = discovered.values.toList(),
            ),
        )
    }

    private fun finishPairing(
        status: String,
        message: String,
        address: String,
    ) {
        pairTimeoutRunnable?.let(mainHandler::removeCallbacks)
        pairTimeoutRunnable = null
        val result = activePairResult ?: return
        val device = probeBleDevice(address)
        cleanupPairing()
        result.success(
            pairResponse(
                status = status,
                message = message,
                device = device,
            ),
        )
    }

    private fun missingBlePermissions(): List<String> {
        val required = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            listOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
            )
        } else {
            listOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

        return required.filter { permission ->
            ContextCompat.checkSelfPermission(this, permission) !=
            PackageManager.PERMISSION_GRANTED
        }
    }

    private fun beginHaylouFitCloudMetricsCollection(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        HaylouFitCloudBridge.collectMetrics(
            context = this,
            address = address,
            timeoutMs = timeoutMs,
            result = result,
        )
    }

    @SuppressLint("MissingPermission")
    private fun beginBleMetricsCollection(
        address: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                ?: run {
                    result.success(
                        metricsResponse(
                            status = "error",
                            message = "BluetoothManager недоступен на этом устройстве.",
                        ),
                    )
                    return
                }
        val adapter = bluetoothManager.adapter
            ?: run {
                result.success(
                    metricsResponse(
                        status = "unsupported",
                        message = "Телефон не поддерживает Bluetooth.",
                    ),
                )
                return
            }

        val remoteDevice = runCatching { adapter.getRemoteDevice(address) }.getOrNull()
            ?: run {
                result.success(
                    metricsResponse(
                        status = "error",
                        message = "Не удалось получить BluetoothDevice по адресу $address.",
                    ),
                )
                return
            }

        closeActiveMetricsGatt()

        activeMetricsResult = result
        activeMetricsAddress = address
        metricsTimeoutMs = timeoutMs
        activeMetricsState = BleMetricsSessionState(address = address)

        val callback = object : BluetoothGattCallback() {
            override fun onConnectionStateChange(
                gatt: BluetoothGatt,
                status: Int,
                newState: Int,
            ) {
                when {
                    status != BluetoothGatt.GATT_SUCCESS -> {
                        finishMetricsCollection(
                            status = "failed",
                            message = "Android вернул ошибку GATT при сборе metrics: status=$status, state=$newState.",
                            gatt = gatt,
                        )
                    }

                    newState == BluetoothProfile.STATE_CONNECTED -> {
                        val discoverStarted =
                            runCatching { gatt.discoverServices() }.getOrDefault(false)
                        if (!discoverStarted) {
                            finishMetricsCollection(
                                status = "failed",
                                message = "Соединение установлено, но discoverServices() не стартовал для metrics bridge.",
                                gatt = gatt,
                            )
                        }
                    }

                    newState == BluetoothProfile.STATE_DISCONNECTED -> {
                        finishMetricsCollection(
                            status = "failed",
                            message = "BLE-сессия разорвалась до завершения сбора metrics.",
                            gatt = gatt,
                        )
                    }
                }
            }

            override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    finishMetricsCollection(
                        status = "failed",
                        message = "discoverServices() для metrics bridge завершился ошибкой Android: $status.",
                        gatt = gatt,
                    )
                    return
                }

                val state = activeMetricsState ?: return
                state.services = gatt.services.map(::gattServiceMap)
                state.hasBatteryService = findCharacteristic(
                    gatt.services,
                    STANDARD_BATTERY_SERVICE_UUID,
                    STANDARD_BATTERY_LEVEL_UUID,
                ) != null
                state.hasHeartRateService = findCharacteristic(
                    gatt.services,
                    STANDARD_HEART_RATE_SERVICE_UUID,
                    STANDARD_HEART_RATE_MEASUREMENT_UUID,
                ) != null
                state.hasPulseOxService = gatt.services.any { service ->
                    normalizeUuid(service.uuid.toString()) == STANDARD_PLX_SERVICE_UUID
                }
                continueMetricsRead(gatt)
            }

            override fun onCharacteristicRead(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
                status: Int,
            ) {
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    continueMetricsRead(gatt)
                    return
                }

                val state = activeMetricsState ?: return
                when (normalizeUuid(characteristic.uuid.toString())) {
                    STANDARD_BATTERY_LEVEL_UUID -> {
                        state.batteryPct = parseBatteryLevel(characteristic)
                        recordMetricSample(
                            state = state,
                            source = "battery_read",
                            batteryPct = state.batteryPct,
                        )
                    }

                    STANDARD_HEART_RATE_MEASUREMENT_UUID -> {
                        state.heartRate = parseHeartRate(characteristic)
                        recordMetricSample(
                            state = state,
                            source = "heart_rate_read",
                            heartRate = state.heartRate,
                        )
                    }

                    STANDARD_PLX_SPOT_CHECK_UUID,
                    STANDARD_PLX_CONTINUOUS_UUID -> {
                        val pulseOx = parsePulseOxMeasurement(characteristic)
                        state.spo2 = pulseOx.spo2 ?: state.spo2
                        state.heartRate = pulseOx.pulseRate ?: state.heartRate
                        recordMetricSample(
                            state = state,
                            source = "pulse_ox_read",
                            heartRate = pulseOx.pulseRate,
                            spo2 = pulseOx.spo2,
                        )
                    }

                    else -> {
                        val heuristic = parseVendorHeuristicSample(characteristic)
                        if (heuristic != null) {
                            state.heartRate = heuristic.pulseRate ?: state.heartRate
                            state.spo2 = heuristic.spo2 ?: state.spo2
                            recordMetricSample(
                                state = state,
                                source = "vendor_read:${shortUuid(characteristic.uuid.toString())}",
                                heartRate = heuristic.pulseRate,
                                spo2 = heuristic.spo2,
                            )
                        }
                    }
                }
                continueMetricsRead(gatt)
            }

            override fun onCharacteristicChanged(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
            ) {
                val state = activeMetricsState ?: return
                when (normalizeUuid(characteristic.uuid.toString())) {
                    STANDARD_HEART_RATE_MEASUREMENT_UUID -> {
                        state.heartRate = parseHeartRate(characteristic)
                        recordMetricSample(
                            state = state,
                            source = "heart_rate_notify",
                            heartRate = state.heartRate,
                        )
                        finishMetricsCollection(
                            status = if (state.hasAnyMetrics()) "ok" else "partial",
                            message = buildMetricsMessage(state),
                            gatt = gatt,
                        )
                    }

                    STANDARD_PLX_SPOT_CHECK_UUID,
                    STANDARD_PLX_CONTINUOUS_UUID -> {
                        val pulseOx = parsePulseOxMeasurement(characteristic)
                        state.spo2 = pulseOx.spo2 ?: state.spo2
                        state.heartRate = pulseOx.pulseRate ?: state.heartRate
                        recordMetricSample(
                            state = state,
                            source = "pulse_ox_notify",
                            heartRate = pulseOx.pulseRate,
                            spo2 = pulseOx.spo2,
                        )
                        finishMetricsCollection(
                            status = if (state.hasAnyMetrics()) "ok" else "partial",
                            message = buildMetricsMessage(state),
                            gatt = gatt,
                        )
                    }

                    else -> {
                        val heuristic = parseVendorHeuristicSample(characteristic)
                        if (heuristic != null) {
                            state.heartRate = heuristic.pulseRate ?: state.heartRate
                            state.spo2 = heuristic.spo2 ?: state.spo2
                            recordMetricSample(
                                state = state,
                                source = "vendor_notify:${shortUuid(characteristic.uuid.toString())}",
                                heartRate = heuristic.pulseRate,
                                spo2 = heuristic.spo2,
                            )
                            finishMetricsCollection(
                                status = if (state.hasAnyMetrics()) "ok" else "partial",
                                message = buildMetricsMessage(state),
                                gatt = gatt,
                            )
                        } else {
                            continueMetricsRead(gatt)
                        }
                    }
                }
            }

            override fun onDescriptorWrite(
                gatt: BluetoothGatt,
                descriptor: android.bluetooth.BluetoothGattDescriptor,
                status: Int,
            ) {
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    continueMetricsRead(gatt)
                }
            }
        }

        activeMetricsCallback = callback
        activeMetricsGatt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            remoteDevice.connectGatt(this, false, callback, BluetoothDevice.TRANSPORT_LE)
        } else {
            remoteDevice.connectGatt(this, false, callback)
        }

        if (activeMetricsGatt == null) {
            activeMetricsCallback = null
            activeMetricsResult = null
            activeMetricsAddress = null
            activeMetricsState = null
            result.success(
                metricsResponse(
                    status = "failed",
                    message = "Android не смог открыть BLE GATT-сессию для metrics bridge.",
                ),
            )
            return
        }

        metricsTimeoutRunnable = Runnable {
            if (activeMetricsAddress == address) {
                val state = activeMetricsState
                finishMetricsCollection(
                    status = if (state?.hasAnyMetrics() == true) "partial" else "timeout",
                    message = if (state?.hasAnyMetrics() == true) {
                        buildMetricsMessage(state)
                    } else {
                        "Metrics bridge не получил battery/heart-rate за отведённое время. Устройство либо не отдало стандартные характеристики, либо нужен ручной запуск измерения на часах."
                    },
                    gatt = activeMetricsGatt,
                )
            }
        }
        mainHandler.postDelayed(metricsTimeoutRunnable!!, timeoutMs)
    }

    private fun continueMetricsRead(gatt: BluetoothGatt) {
        val state = activeMetricsState ?: return

        val batteryCharacteristic = findCharacteristic(
            gatt.services,
            STANDARD_BATTERY_SERVICE_UUID,
            STANDARD_BATTERY_LEVEL_UUID,
        )
        if (!state.batteryAttempted && batteryCharacteristic != null) {
            state.batteryAttempted = true
            if (canReadCharacteristic(batteryCharacteristic)) {
                val started = runCatching { gatt.readCharacteristic(batteryCharacteristic) }.getOrDefault(false)
                if (started) {
                    return
                }
            }
        }

        val heartCharacteristic = findCharacteristic(
            gatt.services,
            STANDARD_HEART_RATE_SERVICE_UUID,
            STANDARD_HEART_RATE_MEASUREMENT_UUID,
        )
        if (!state.heartAttempted && heartCharacteristic != null) {
            state.heartAttempted = true
            if (canReadCharacteristic(heartCharacteristic)) {
                val started = runCatching { gatt.readCharacteristic(heartCharacteristic) }.getOrDefault(false)
                if (started) {
                    return
                }
            }
            if (canNotifyCharacteristic(heartCharacteristic) && !state.heartNotificationArmed) {
                state.heartNotificationArmed = true
                val enabled = enableNotification(gatt, heartCharacteristic)
                if (enabled) {
                    return
                }
            }
        }

        val pulseOxCharacteristic =
            findPulseOxCharacteristic(gatt.services)
        if (!state.pulseOxAttempted && pulseOxCharacteristic != null) {
            state.pulseOxAttempted = true
            if (canReadCharacteristic(pulseOxCharacteristic)) {
                val started = runCatching { gatt.readCharacteristic(pulseOxCharacteristic) }.getOrDefault(false)
                if (started) {
                    return
                }
            }
            if (canNotifyCharacteristic(pulseOxCharacteristic) && !state.pulseOxNotificationArmed) {
                state.pulseOxNotificationArmed = true
                val enabled = enableNotification(gatt, pulseOxCharacteristic)
                if (enabled) {
                    return
                }
            }
        }

        for ((service, characteristic) in prioritizedVendorCharacteristics(gatt.services)) {
            val candidateId = "${service.uuid}/${characteristic.uuid}"
            if (!state.vendorReadIds.contains(candidateId) &&
                canReadCharacteristic(characteristic)
            ) {
                state.vendorReadIds += candidateId
                val started = runCatching { gatt.readCharacteristic(characteristic) }.getOrDefault(false)
                if (started) {
                    return
                }
            }

            if (!state.vendorNotificationIds.contains(candidateId) &&
                canNotifyCharacteristic(characteristic)
            ) {
                state.vendorNotificationIds += candidateId
                val enabled = enableNotification(gatt, characteristic)
                if (enabled) {
                    return
                }
            }
        }

        finishMetricsCollection(
            status = if (state.hasAnyMetrics()) "ok" else "partial",
            message = buildMetricsMessage(state),
            gatt = gatt,
        )
    }

    private fun recordMetricSample(
        state: BleMetricsSessionState,
        source: String,
        heartRate: Int? = null,
        spo2: Int? = null,
        batteryPct: Int? = null,
    ) {
        if (heartRate == null && spo2 == null && batteryPct == null) {
            return
        }

        val next = mapOf(
            "sampledAtIso" to utcNowIso(),
            "source" to source,
            "heartRate" to heartRate,
            "spo2" to spo2,
            "batteryPct" to batteryPct,
        )
        val last = state.samples.lastOrNull()
        if (last != null &&
            last["source"] == next["source"] &&
            last["heartRate"] == next["heartRate"] &&
            last["spo2"] == next["spo2"] &&
            last["batteryPct"] == next["batteryPct"]
        ) {
            return
        }
        state.samples += next
    }

    private fun buildMetricsMessage(state: BleMetricsSessionState): String {
        val chunks = mutableListOf<String>()
        val hasVendorHeuristic = state.samples.any { sample ->
            (sample["source"] as? String)?.startsWith("vendor_") == true
        }
        if (state.heartRate != null) {
            chunks += "pulse ${state.heartRate} bpm"
        }
        if (state.spo2 != null) {
            chunks += "SpO2 ${state.spo2}%"
        }
        if (state.batteryPct != null) {
            chunks += "battery ${state.batteryPct}%"
        }

        if (chunks.isEmpty()) {
            val services = mutableListOf<String>()
            if (state.hasBatteryService) {
                services += "Battery"
            }
            if (state.hasHeartRateService) {
                services += "HeartRate"
            }
            if (state.hasPulseOxService) {
                services += "PulseOx"
            }
            return if (services.isEmpty()) {
                "Metrics bridge подключился, но устройство не отдало стандартные Battery/HeartRate/PulseOx сервисы."
            } else {
                "Metrics bridge увидел стандартные сервисы (${services.joinToString(", ")}), но реальных значений пока не получил."
            }
        }

        val base = if (hasVendorHeuristic) {
            "Найден реальный BLE sample через vendor-heuristic bridge: ${chunks.joinToString(", ")}."
        } else {
            "Найден реальный BLE sample: ${chunks.joinToString(", ")}."
        }
        return if (state.hasPulseOxService && state.spo2 == null) {
            "$base PulseOx service есть, но устройство пока не отдало пригодное SpO2 measurement."
        } else {
            base
        }
    }

    private fun BleMetricsSessionState.hasAnyMetrics(): Boolean {
        return batteryPct != null || heartRate != null || spo2 != null
    }

    private fun finishMetricsCollection(
        status: String,
        message: String,
        gatt: BluetoothGatt?,
    ) {
        metricsTimeoutRunnable?.let(mainHandler::removeCallbacks)
        metricsTimeoutRunnable = null

        val result = activeMetricsResult ?: run {
            closeActiveMetricsGatt()
            return
        }

        val address = activeMetricsAddress ?: gatt?.device?.address.orEmpty()
        val device = if (address.isBlank()) null else probeBleDevice(address)
        val state = activeMetricsState

        activeMetricsResult = null
        activeMetricsAddress = null

        closeActiveMetricsGatt()

        result.success(
            metricsResponse(
                status = status,
                message = message,
                device = device,
                services = state?.services ?: emptyList(),
                samples = state?.samples ?: emptyList(),
                sampledAtIso = utcNowIso(),
                batteryPct = state?.batteryPct,
                heartRate = state?.heartRate,
                spo2 = state?.spo2,
                hasBatteryService = state?.hasBatteryService == true,
                hasHeartRateService = state?.hasHeartRateService == true,
                hasPulseOxService = state?.hasPulseOxService == true,
            ),
        )
    }

    private fun ensureBondReceiver() {
        if (bondReceiverRegistered) {
            return
        }

        registerReceiver(
            bondReceiver,
            IntentFilter(BluetoothDevice.ACTION_BOND_STATE_CHANGED),
        )
        bondReceiverRegistered = true
    }

    private fun cleanupPairing() {
        activePairResult = null
        activePairAddress = null
    }

    private fun runtimeSnapshot(
        resolveHealthConnectPermissions: Boolean = false,
    ): Map<String, Any?> {
        val bluetoothManager =
            getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter = bluetoothManager?.adapter
        val missingBlePermissions = missingBlePermissions()
        val missingActivityRecognitionPermissions = missingActivityRecognitionPermissions()
        val missingBodySensorPermissions = missingBodySensorPermissions()
        val healthConnectStatus =
            HealthConnectBridge.runtimeStatus(
                this,
                resolveGrantedPermissions = resolveHealthConnectPermissions,
            )
        return mapOf(
            "platform" to "android",
            "bluetoothEnabled" to (adapter?.isEnabled == true),
            "bluetoothPermissionGranted" to missingBlePermissions.isEmpty(),
            "activityRecognitionPermissionGranted" to
                missingActivityRecognitionPermissions.isEmpty(),
            "bodySensorsPermissionGranted" to missingBodySensorPermissions.isEmpty(),
            "healthConnectInstalled" to healthConnectStatus.installed,
            "healthConnectSettingsAvailable" to healthConnectStatus.settingsAvailable,
            "healthConnectManageAccessAvailable" to
                healthConnectStatus.manageAccessAvailable,
            "healthConnectPermissionsGranted" to
                healthConnectStatus.permissionsGranted,
            "healthConnectProviderUpdateRequired" to
                healthConnectStatus.providerUpdateRequired,
            "healthConnectPermissionRequestAvailable" to
                healthConnectStatus.permissionRequestAvailable,
            "healthConnectManualPermissionMode" to
                healthConnectStatus.manualPermissionMode,
            "healthConnectUnsupportedReason" to
                healthConnectStatus.unsupportedReason,
            "healthConnectRateLimitUntilIso" to
                RuntimePrefs.healthConnectRateLimitUntilIso(this),
            "missingHealthConnectPermissions" to
                healthConnectStatus.missingPermissions,
            "healthConnectAvailable" to healthConnectStatus.available,
            "notificationsEnabled" to AndroidNotificationHelper.notificationsEnabled(this),
            "notificationPermissionGranted" to AndroidNotificationHelper.notificationPermissionGranted(this),
            "apkInstallPermissionGranted" to canRequestPackageInstalls(),
            "missingBlePermissions" to missingBlePermissions,
        ) + DeviceIdentity.snapshot(this) + RuntimePrefs.runtimeServiceSnapshot(this)
    }

    private fun lightweightRuntimeSnapshot(): Map<String, Any?> {
        return runtimeSnapshot(resolveHealthConnectPermissions = false)
    }

    private fun canRequestPackageInstalls(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            packageManager.canRequestPackageInstalls()
    }

    private fun openDownloadedApkInstaller(fileName: String): Boolean {
        val downloadedFile = AppUpdateApkFiles.downloadedFileOrNull(this, fileName)
        if (downloadedFile == null) {
            Log.w(PERMISSION_LOG_TAG, "APK installer reopen rejected invalid file name: $fileName")
            return false
        }

        if (!downloadedFile.exists() || !downloadedFile.isFile) {
            Log.w(PERMISSION_LOG_TAG, "APK installer reopen file missing: ${downloadedFile.absolutePath}")
            return false
        }

        return runCatching {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                val apkUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.ota_update_provider",
                    downloadedFile,
                )
                Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                    data = apkUri
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            } else {
                @Suppress("DEPRECATION")
                android.net.Uri.fromFile(downloadedFile).let { apkUri ->
                    Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(
                            apkUri,
                            "application/vnd.android.package-archive",
                        )
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                }
            }
            startActivity(intent)
            true
        }.getOrElse { error ->
            Log.e(PERMISSION_LOG_TAG, "Failed to reopen APK installer.", error)
            false
        }
    }

    private fun missingActivityRecognitionPermissions(): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return emptyList()
        }
        return listOf(Manifest.permission.ACTIVITY_RECOGNITION).filter { permission ->
            ContextCompat.checkSelfPermission(this, permission) !=
                PackageManager.PERMISSION_GRANTED
        }
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            true
        }.getOrDefault(false)
    }

    private fun canResolveIntent(action: String): Boolean {
        return Intent(action).resolveActivity(packageManager) != null
    }

    private fun missingBodySensorPermissions(): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return emptyList()
        }
        return listOf(Manifest.permission.BODY_SENSORS).filter { permission ->
            ContextCompat.checkSelfPermission(this, permission) !=
                PackageManager.PERMISSION_GRANTED
        }
    }

    @SuppressLint("MissingPermission")
    private fun bondedAddresses(adapter: BluetoothAdapter?): Set<String> {
        if (adapter == null || !hasBluetoothConnectPermission()) {
            return emptySet()
        }

        return runCatching {
            adapter.bondedDevices
                .mapNotNull { device -> device.address }
                .toSet()
        }.getOrDefault(emptySet())
    }

    @SuppressLint("MissingPermission")
    private fun connectedGattAddresses(
        bluetoothManager: BluetoothManager?,
    ): Set<String> {
        if (bluetoothManager == null || !hasBluetoothConnectPermission()) {
            return emptySet()
        }

        return runCatching {
            bluetoothManager.getConnectedDevices(BluetoothProfile.GATT)
                .mapNotNull { device -> device.address }
                .toSet()
        }.getOrDefault(emptySet())
    }

    private fun hasBluetoothConnectPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.BLUETOOTH_CONNECT,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun normalizeUuid(uuid: String): String = uuid.lowercase(Locale.US)

    private fun findCharacteristic(
        services: List<BluetoothGattService>,
        serviceUuid: String,
        characteristicUuid: String,
    ): BluetoothGattCharacteristic? {
        val normalizedServiceUuid = serviceUuid.lowercase(Locale.US)
        val normalizedCharacteristicUuid = characteristicUuid.lowercase(Locale.US)
        return services
            .firstOrNull { service ->
                normalizeUuid(service.uuid.toString()) == normalizedServiceUuid
            }
            ?.characteristics
            ?.firstOrNull { characteristic ->
                normalizeUuid(characteristic.uuid.toString()) == normalizedCharacteristicUuid
            }
    }

    private fun findPulseOxCharacteristic(
        services: List<BluetoothGattService>,
    ): BluetoothGattCharacteristic? {
        val pulseOxService = services.firstOrNull { service ->
            normalizeUuid(service.uuid.toString()) == STANDARD_PLX_SERVICE_UUID
        } ?: return null

        return pulseOxService.characteristics.firstOrNull { characteristic ->
            val uuid = normalizeUuid(characteristic.uuid.toString())
            uuid == STANDARD_PLX_SPOT_CHECK_UUID || uuid == STANDARD_PLX_CONTINUOUS_UUID
        }
    }

    private fun prioritizedVendorCharacteristics(
        services: List<BluetoothGattService>,
    ): List<Pair<BluetoothGattService, BluetoothGattCharacteristic>> {
        val candidates = mutableListOf<Pair<Int, Pair<BluetoothGattService, BluetoothGattCharacteristic>>>()
        for (service in services) {
            val serviceUuid = normalizeUuid(service.uuid.toString())
            if (serviceUuid == STANDARD_BATTERY_SERVICE_UUID ||
                serviceUuid == STANDARD_HEART_RATE_SERVICE_UUID ||
                serviceUuid == STANDARD_PLX_SERVICE_UUID
            ) {
                continue
            }

            for (characteristic in service.characteristics) {
                val characteristicUuid = normalizeUuid(characteristic.uuid.toString())
                val priority = vendorPriorityScore(serviceUuid, characteristicUuid)
                candidates += priority to (service to characteristic)
            }
        }
        return candidates.sortedBy { it.first }.map { it.second }
    }

    private fun vendorPriorityScore(
        serviceUuid: String,
        characteristicUuid: String,
    ): Int {
        if (PRIORITY_VENDOR_CHARACTERISTIC_UUIDS.contains(characteristicUuid)) {
            return 0
        }
        if (PRIORITY_VENDOR_SERVICE_UUIDS.contains(serviceUuid)) {
            return 1
        }
        if (isLikelyVendorUuid(characteristicUuid)) {
            return 2
        }
        if (isLikelyVendorUuid(serviceUuid)) {
            return 3
        }
        return 4
    }

    private fun isLikelyVendorUuid(uuid: String): Boolean {
        val short = shortUuid(uuid)
        return short.startsWith("ff") || short.startsWith("fe") || short.startsWith("fd")
    }

    private fun canReadCharacteristic(characteristic: BluetoothGattCharacteristic): Boolean {
        return (characteristic.properties and BluetoothGattCharacteristic.PROPERTY_READ) != 0
    }

    private fun canNotifyCharacteristic(characteristic: BluetoothGattCharacteristic): Boolean {
        val properties = characteristic.properties
        return (properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0 ||
            (properties and BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0
    }

    @SuppressLint("MissingPermission")
    private fun enableNotification(
        gatt: BluetoothGatt,
        characteristic: BluetoothGattCharacteristic,
    ): Boolean {
        val setLocal = runCatching {
            gatt.setCharacteristicNotification(characteristic, true)
        }.getOrDefault(false)
        if (!setLocal) {
            return false
        }

        val descriptor = characteristic.getDescriptor(java.util.UUID.fromString(CCCD_UUID))
            ?: return false
        val value = if ((characteristic.properties and BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0) {
            BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
        } else {
            BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
        }
        descriptor.value = value
        return runCatching { gatt.writeDescriptor(descriptor) }.getOrDefault(false)
    }

    private fun parseBatteryLevel(characteristic: BluetoothGattCharacteristic): Int? {
        val value = characteristic.value ?: return null
        if (value.isEmpty()) {
            return null
        }
        return value[0].toInt() and 0xFF
    }

    private fun parseHeartRate(characteristic: BluetoothGattCharacteristic): Int? {
        val value = characteristic.value ?: return null
        if (value.size < 2) {
            return null
        }

        val flags = value[0].toInt() and 0xFF
        return if ((flags and 0x01) != 0) {
            if (value.size < 3) {
                null
            } else {
                ((value[2].toInt() and 0xFF) shl 8) or (value[1].toInt() and 0xFF)
            }
        } else {
            value[1].toInt() and 0xFF
        }
    }

    private fun parsePulseOxMeasurement(
        characteristic: BluetoothGattCharacteristic,
    ): PulseOxMeasurement {
        val value = characteristic.value ?: return PulseOxMeasurement(null, null)
        if (value.size < 5) {
            return PulseOxMeasurement(null, null)
        }

        val spo2Raw = parseSfloat(value[1].toInt() and 0xFF, value[2].toInt() and 0xFF)
        val pulseRaw = parseSfloat(value[3].toInt() and 0xFF, value[4].toInt() and 0xFF)

        return PulseOxMeasurement(
            spo2 = normalizePulseOxValue(spo2Raw),
            pulseRate = normalizePulseRateValue(pulseRaw),
        )
    }

    private fun parseVendorHeuristicSample(
        characteristic: BluetoothGattCharacteristic,
    ): PulseOxMeasurement? {
        val value = characteristic.value ?: return null
        if (value.isEmpty()) {
            return null
        }

        if (value.size == 1) {
            val single = value[0].toInt() and 0xFF
            if (single in 30..220) {
                return PulseOxMeasurement(null, single)
            }
            if (single in 70..100) {
                return PulseOxMeasurement(single, null)
            }
            return null
        }

        val bytes = value.map { it.toInt() and 0xFF }
        for (i in bytes.indices) {
            val current = bytes[i]
            if (current !in 20..220) {
                continue
            }
            for (j in bytes.indices) {
                if (i == j) {
                    continue
                }
                val pair = bytes[j]
                if (current in 30..220 && pair in 70..100) {
                    return PulseOxMeasurement(pair, current)
                }
            }
        }

        val first = bytes.firstOrNull()
        return if (first != null && first in 30..220) {
            PulseOxMeasurement(null, first)
        } else {
            null
        }
    }

    private fun shortUuid(uuid: String): String {
        val normalized = normalizeUuid(uuid)
        return if (normalized.length >= 8) normalized.substring(4, 8) else normalized
    }

    private fun parseSfloat(lsb: Int, msb: Int): Double? {
        val raw = ((msb and 0xFF) shl 8) or (lsb and 0xFF)
        if (raw == 0x07FF || raw == 0x0800 || raw == 0x0801 || raw == 0x07FE) {
            return null
        }

        var mantissa = raw and 0x0FFF
        if ((mantissa and 0x0800) != 0) {
            mantissa = mantissa or -0x1000
        }

        var exponent = (raw shr 12) and 0x000F
        if ((exponent and 0x0008) != 0) {
            exponent = exponent or -0x0010
        }

        return mantissa * Math.pow(10.0, exponent.toDouble())
    }

    private fun normalizePulseOxValue(value: Double?): Int? {
        if (value == null || value.isNaN() || value <= 0.0) {
            return null
        }
        val rounded = value.toInt()
        return if (rounded in 50..100) rounded else null
    }

    private fun normalizePulseRateValue(value: Double?): Int? {
        if (value == null || value.isNaN() || value <= 0.0) {
            return null
        }
        val rounded = value.toInt()
        return if (rounded in 20..255) rounded else null
    }

    private fun gattServiceMap(service: BluetoothGattService): Map<String, Any?> {
        return mapOf(
            "uuid" to service.uuid.toString(),
            "isPrimary" to (service.type == BluetoothGattService.SERVICE_TYPE_PRIMARY),
            "characteristics" to service.characteristics.map(::gattCharacteristicMap),
        )
    }

    private fun gattCharacteristicMap(
        characteristic: BluetoothGattCharacteristic,
    ): Map<String, Any?> {
        return mapOf(
            "uuid" to characteristic.uuid.toString(),
            "propertiesLabel" to describeGattProperties(characteristic.properties),
        )
    }

    private fun describeGattProperties(properties: Int): String {
        val labels = mutableListOf<String>()
        if ((properties and BluetoothGattCharacteristic.PROPERTY_READ) != 0) {
            labels += "read"
        }
        if ((properties and BluetoothGattCharacteristic.PROPERTY_WRITE) != 0) {
            labels += "write"
        }
        if ((properties and BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0) {
            labels += "write_nr"
        }
        if ((properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0) {
            labels += "notify"
        }
        if ((properties and BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0) {
            labels += "indicate"
        }
        if ((properties and BluetoothGattCharacteristic.PROPERTY_BROADCAST) != 0) {
            labels += "broadcast"
        }
        return if (labels.isEmpty()) {
            "none"
        } else {
            labels.joinToString(", ")
        }
    }

    @SuppressLint("MissingPermission")
    private fun closeActiveGatt() {
        sessionTimeoutRunnable?.let(mainHandler::removeCallbacks)
        sessionTimeoutRunnable = null
        runCatching { activeGatt?.disconnect() }
        runCatching { activeGatt?.close() }
        activeGatt = null
        activeGattCallback = null
    }

    @SuppressLint("MissingPermission")
    private fun closeActiveMetricsGatt() {
        metricsTimeoutRunnable?.let(mainHandler::removeCallbacks)
        metricsTimeoutRunnable = null
        runCatching { activeMetricsGatt?.disconnect() }
        runCatching { activeMetricsGatt?.close() }
        activeMetricsGatt = null
        activeMetricsCallback = null
        activeMetricsState = null
    }

    private fun response(
        status: String,
        message: String,
        devices: List<Map<String, Any?>> = emptyList(),
        missingPermissions: List<String> = emptyList(),
    ): Map<String, Any> {
        return mapOf(
            "status" to status,
            "message" to message,
            "devices" to devices,
            "missingPermissions" to missingPermissions,
        )
    }

    private fun pairResponse(
        status: String,
        message: String,
        device: Map<String, Any?>? = null,
        missingPermissions: List<String> = emptyList(),
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "message" to message,
            "device" to device,
            "missingPermissions" to missingPermissions,
        )
    }

    private fun sessionResponse(
        status: String,
        message: String,
        device: Map<String, Any?>? = null,
        services: List<Map<String, Any?>> = emptyList(),
        missingPermissions: List<String> = emptyList(),
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "message" to message,
            "device" to device,
            "services" to services,
            "missingPermissions" to missingPermissions,
        )
    }

    private fun metricsResponse(
        status: String,
        message: String,
        device: Map<String, Any?>? = null,
        services: List<Map<String, Any?>> = emptyList(),
        samples: List<Map<String, Any?>> = emptyList(),
        missingPermissions: List<String> = emptyList(),
        sampledAtIso: String = "",
        batteryPct: Int? = null,
        heartRate: Int? = null,
        spo2: Int? = null,
        hasBatteryService: Boolean = false,
        hasHeartRateService: Boolean = false,
        hasPulseOxService: Boolean = false,
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "message" to message,
            "device" to device,
            "services" to services,
            "samples" to samples,
            "missingPermissions" to missingPermissions,
            "sampledAtIso" to sampledAtIso,
            "batteryPct" to batteryPct,
            "heartRate" to heartRate,
            "spo2" to spo2,
            "hasBatteryService" to hasBatteryService,
            "hasHeartRateService" to hasHeartRateService,
            "hasPulseOxService" to hasPulseOxService,
        )
    }

    private fun utcNowIso(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        formatter.timeZone = TimeZone.getTimeZone("UTC")
        return formatter.format(Date())
    }

    override fun onDestroy() {
        if (bondReceiverRegistered) {
            runCatching { unregisterReceiver(bondReceiver) }
            bondReceiverRegistered = false
        }
        cleanupSystemMetricsListener()
        closeActiveGatt()
        closeActiveMetricsGatt()
        super.onDestroy()
    }
}
