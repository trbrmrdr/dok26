package com.example.watch_guard_flutter

import android.app.Activity
import android.os.Bundle
import android.util.TypedValue
import android.widget.ScrollView
import android.widget.TextView
import androidx.health.connect.client.PermissionController

class HealthConnectOnboardingActivity : Activity() {
    companion object {
        private const val REQUEST_HEALTH_CONNECT_PERMISSIONS = 24023
    }

    private val healthConnectPermissionContract =
        PermissionController.createRequestPermissionResultContract(
            HealthConnectBridge.providerPackageName,
        )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val status =
            HealthConnectBridge.runtimeStatus(
                this,
                resolveGrantedPermissions = false,
            )
        if (!status.available) {
            showFallbackText(
                "Health Connect runtime сейчас недоступен. Открой Health Connect, заверши onboarding и повтори подключение.",
            )
            return
        }

        runCatching {
            @Suppress("DEPRECATION")
            startActivityForResult(
                healthConnectPermissionContract.createIntent(
                    this,
                    HealthConnectBridge.requiredReadPermissions(this),
                ),
                REQUEST_HEALTH_CONNECT_PERMISSIONS,
            )
        }.onFailure {
            showFallbackText(
                "Не удалось открыть системный экран Health Connect: ${it.message ?: it}",
            )
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: android.content.Intent?,
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_HEALTH_CONNECT_PERMISSIONS) {
            finish()
        }
    }

    private fun showFallbackText(text: String) {
        val density = resources.displayMetrics.density
        val paddingPx = (24 * density).toInt()
        val body =
            TextView(this).apply {
                setPadding(paddingPx, paddingPx, paddingPx, paddingPx)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                this.text = text
            }
        setContentView(
            ScrollView(this).apply {
                addView(body)
            },
        )
    }
}
