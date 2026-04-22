package com.example.watch_guard_flutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action
        if (
            action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_LOCKED_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }

        RuntimePrefs.markBootRecoveryPending(context)
        RuntimeForegroundService.start(
            context = context,
            reason =
                when (action) {
                    Intent.ACTION_MY_PACKAGE_REPLACED -> "package_replaced"
                    Intent.ACTION_LOCKED_BOOT_COMPLETED -> "locked_boot"
                    else -> "boot_completed"
                },
        )
    }
}
