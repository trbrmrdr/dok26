package com.example.watch_guard_flutter

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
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
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.LinkedHashMap
import java.util.Locale
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "watch_guard_flutter/device_scan"
        private const val REQUEST_BLE_PERMISSIONS = 24018
    }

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
    private var activeGatt: BluetoothGatt? = null
    private var activeGattCallback: BluetoothGattCallback? = null
    private var activeScanner: BluetoothLeScanner? = null
    private var activeCallback: ScanCallback? = null
    private var activeTimeoutMs: Long = 8000L
    private var scanTimeoutRunnable: Runnable? = null
    private var pairTimeoutRunnable: Runnable? = null
    private var sessionTimeoutRunnable: Runnable? = null
    private val discovered = LinkedHashMap<String, Map<String, Any?>>()
    private var bondReceiverRegistered = false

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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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

            else -> result.notImplemented()
        }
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

        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        val action = pendingPermissionAction
        val address = pendingPermissionAddress
        pendingPermissionAction = null
        pendingPermissionAddress = null

        val denied = permissions.filterIndexed { index, _ ->
            grantResults.getOrNull(index) != PackageManager.PERMISSION_GRANTED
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
        closeActiveGatt()
        super.onDestroy()
    }
}
