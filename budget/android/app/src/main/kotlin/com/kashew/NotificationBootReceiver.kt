package com.kashew

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class NotificationBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != "com.htc.intent.action.QUICKBOOT_POWERON"
        ) {
            return
        }

        // Alarms are cleared by a reboot or an app update, so schedule the backups again
        // A backup may also have been missed while the phone was off
        val pending = goAsync()
        val appContext = context.applicationContext
        Thread {
            try {
                AutoBackup.catchUp(appContext)
            } finally {
                pending.finish()
            }
        }.start()

        // Chinese-vendor ROMs often do not rebind NotificationListenerService automatically after boot/app update.
        // Actively request one rebind here; requestRebind only triggers binding and does not alter "Notification access",
        // so it avoids the problem of "rebinding via disable -> enable component loses the permission".
        if (TransactionScannerService.isAccessGranted(context)) {
            val requested = TransactionScannerService.requestRebindNow(context)
            Log.d("KashewBoot", "Boot/package-replaced rebind requested: $requested")
        }
    }
}
