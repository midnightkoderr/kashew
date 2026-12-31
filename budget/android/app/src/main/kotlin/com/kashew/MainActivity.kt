package com.kashew

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val notificationChannel = "com.kashew/notification_listener"
    private val appIconChannel = "com.kashew/app_icon"
    private val autoBackupChannel = "com.kashew/auto_backup"
    private val privacyChannel = "com.kashew/privacy"
    private val requestBackupFolder = 4712
    private var pendingFolderResult: MethodChannel.Result? = null
    // Launcher aliases declared in AndroidManifest.xml, keyed by the name used in Dart
    private val iconAliases = mapOf(
        "white" to "IconWhite",
        "black" to "IconBlack",
        "ledger-white" to "IconLedgerWhite",
        "ledger-black" to "IconLedgerBlack",
    )

    private var pendingTransactionPayload: String? = null

    companion object {
        // Lets native components such as TransactionScannerService push messages to Dart
        var binaryMessenger: BinaryMessenger? = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Cold start: only record the pending payload; Dart pulls it actively later
        pendingTransactionPayload = intent.getStringExtra("transaction_payload")
        // Make up for a missed scheduled backup and make sure the next alarm exists
        val appContext = applicationContext
        Thread { AutoBackup.catchUp(appContext) }.start()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Warm start: app already running, push directly to Dart
        val payload = intent.getStringExtra("transaction_payload")
        if (payload != null) {
            pendingTransactionPayload = payload
            pushPayloadToDart(payload)
        }
    }

    private fun pushPayloadToDart(payload: String) {
        val messenger = binaryMessenger ?: return
        MethodChannel(messenger, notificationChannel).invokeMethod("onTransactionPayload", payload)
    }

    private fun autoBackupStatus(): Map<String, Any?> {
        val uri = AutoBackup.treeUri(this)
        val prefs = AutoBackup.prefs(this)
        return mapOf(
            "enabled" to AutoBackup.isEnabled(this),
            "folder" to AutoBackup.folderLabel(uri),
            "intervalDays" to AutoBackup.intervalDays(this),
            "lastBackupMillis" to prefs.getLong("lastBackupMillis", 0L),
            "lastResult" to prefs.getString("lastResult", null),
            "lastUnchangedMillis" to prefs.getLong("lastUnchangedMillis", 0L),
            "nextBackupMillis" to AutoBackup.nextBackupMillis(this),
            "encrypted" to AutoBackup.isEncrypted(this),
            "receiptStorage" to ReceiptBackup.storage(this),
            "batteryRestricted" to !(getSystemService(POWER_SERVICE) as PowerManager)
                .isIgnoringBatteryOptimizations(packageName),
        )
    }

    /** Runs work that is too slow for the main thread and returns what it gives to Dart */
    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        Thread {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: BackupCrypto.WrongPasswordException) {
                runOnUiThread { result.error("wrong_password", e.message, null) }
            } catch (e: Exception) {
                Log.e("KashewAutoBackup", "Backup work failed", e)
                runOnUiThread { result.error("failed", e.message, null) }
            }
        }.start()
    }

    /** Asks Android to let Kashew run in the background */
    private fun openBatterySettings() {
        try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")),
            )
        } catch (e: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (e: Exception) {
                Log.e("KashewAutoBackup", "No battery settings on this phone", e)
            }
        }
    }

    /** Shows a blank card instead of the app's content in the list of recent apps */
    private fun setHideInRecents(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        } else if (hide) {
            // The only way before Android 13. It also blocks screenshots
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun pickBackupFolder(result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("busy", "A folder is already being picked", null)
            return
        }
        pendingFolderResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        startActivityForResult(intent, requestBackupFolder)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != requestBackupFolder) return
        val result = pendingFolderResult ?: return
        pendingFolderResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null) // cancelled
            return
        }
        try {
            val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            contentResolver.takePersistableUriPermission(uri, flags)
            // Release the previous folder so the app does not keep access it no longer needs
            val old = AutoBackup.treeUri(this)
            if (old != null && old != uri) {
                try {
                    contentResolver.releasePersistableUriPermission(old, flags)
                } catch (e: Exception) {
                }
            }
            AutoBackup.prefs(this).edit().putString("treeUri", uri.toString()).apply()
            AutoBackup.forgetFailures(this)
            AutoBackup.schedule(this)
            result.success(autoBackupStatus())
        } catch (e: Exception) {
            Log.e("KashewAutoBackup", "Could not keep access to the folder", e)
            result.error("no_access", e.message, null)
        }
    }

    private fun aliasComponent(alias: String) = ComponentName(packageName, "$packageName.$alias")

    private fun getCurrentAppIcon(): String {
        for ((name, alias) in iconAliases) {
            val state = packageManager.getComponentEnabledSetting(aliasComponent(alias))
            val enabled = state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                (state == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && name == "white")
            if (enabled) return name
        }
        return "white"
    }

    // Enable the chosen launcher alias first, then disable the others, so the app is
    // never left without a launcher icon
    private fun setAppIcon(name: String): Boolean {
        return try {
            packageManager.setComponentEnabledSetting(
                aliasComponent(iconAliases.getValue(name)),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            for ((other, alias) in iconAliases) {
                if (other == name) continue
                packageManager.setComponentEnabledSetting(
                    aliasComponent(alias),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (e: Exception) {
            Log.e("KashewIcon", "Failed to switch app icon", e)
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        binaryMessenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            autoBackupChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getStatus" -> result.success(autoBackupStatus())
                "pickFolder" -> pickBackupFolder(result)
                "setEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    AutoBackup.prefs(this).edit().putBoolean("enabled", enabled).apply()
                    AutoBackup.forgetFailures(this)
                    AutoBackup.schedule(this)
                    result.success(autoBackupStatus())
                }
                "setInterval" -> {
                    val days = call.argument<Int>("days") ?: 1
                    AutoBackup.prefs(this).edit().putInt("intervalDays", if (days >= 7) 7 else 1).apply()
                    AutoBackup.schedule(this)
                    result.success(autoBackupStatus())
                }
                "allowBackground" -> {
                    openBatterySettings()
                    result.success(null)
                }
                "setPassword" -> inBackground(result) {
                    AutoBackup.setPassword(applicationContext, call.argument<String>("password"))
                    autoBackupStatus()
                }
                "encrypt" -> inBackground(result) {
                    AutoBackup.encrypt(applicationContext, call.argument<ByteArray>("data")!!)
                }
                "saveInFolder" -> inBackground(result) {
                    AutoBackup.saveInFolder(
                        applicationContext, call.argument<String>("name")!!, call.argument<ByteArray>("data")!!,
                        call.argument<String>("subfolder").orEmpty(),
                    )
                }
                "isEncryptedFile" -> inBackground(result) {
                    AutoBackup.isEncryptedFile(File(call.argument<String>("path")!!))
                }
                "decryptFile" -> inBackground(result) {
                    AutoBackup.decryptFile(
                        applicationContext, File(call.argument<String>("path")!!), call.argument<String>("password"),
                    ).path
                }
                "setReceiptStorage" -> {
                    ReceiptBackup.setStorage(this, call.argument<String>("storage")!!)
                    result.success(autoBackupStatus())
                }
                "syncReceipts" -> inBackground(result) {
                    ReceiptBackup.sync(applicationContext)
                    null
                }
                "listReceipts" -> inBackground(result) {
                    ReceiptBackup.list(applicationContext, call.argument<String>("transactionPk")!!)
                }
                "openReceipt" -> inBackground(result) {
                    ReceiptBackup.open(applicationContext, call.argument<String>("name")!!)
                }
                "restoreReceipts" -> inBackground(result) {
                    ReceiptBackup.restore(
                        applicationContext, call.argument<List<String>>("transactionPks").orEmpty().toSet(),
                        call.argument<String>("password"),
                    )
                }
                "backupNow" -> {
                    Thread {
                        val ok = AutoBackup.runBackup(applicationContext, force = true)
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            privacyChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setHideInRecents" -> {
                    setHideInRecents(call.argument<Boolean>("hide") ?: false)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            appIconChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppIcon" -> result.success(getCurrentAppIcon())
                "setAppIcon" -> {
                    val name = call.argument<String>("icon")
                    if (name == null || !iconAliases.containsKey(name)) {
                        result.error("bad_icon", "Unknown icon: $name", null)
                    } else {
                        result.success(setAppIcon(name))
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notificationChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                // Old method name kept for compatibility; behavior is now a safe requestRebind,
                // no longer rebinding via "disable -> enable component" (some ROMs lose notification access that way)
                "forceRestartNotificationListener" -> {
                    forceRebindNotificationListener(result)
                }
                "requestNotificationListenerRebind" -> {
                    requestNotificationListenerRebind(result)
                }
                "isNotificationAccessGranted" -> {
                    result.success(isNotificationAccessGranted())
                }
                "getNotificationListenerStatus" -> {
                    result.success(
                        mapOf(
                            "granted" to TransactionScannerService.isAccessGranted(this),
                            "connected" to TransactionScannerService.isConnected(),
                        ),
                    )
                }
                "getDetectedPayments" -> result.success(DetectedPayments.asJson(this))
                "removeDetectedPayment" -> {
                    call.argument<String>("id")?.let { DetectedPayments.remove(this, it) }
                    result.success(null)
                }
                "clearDetectedPayments" -> {
                    DetectedPayments.clear(this)
                    result.success(null)
                }
                "openNotificationAccessSettings" -> {
                    openNotificationAccessSettings()
                    result.success(true)
                }
                "getPendingTransactionPayload" -> {
                    val payload = pendingTransactionPayload
                    pendingTransactionPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isNotificationAccessGranted(): Boolean {
        return TransactionScannerService.isAccessGranted(this)
    }

    private fun openNotificationAccessSettings() {
        // On API 30+ open this app's "Notification access" detail page directly so the user only flips a switch;
        // some Chinese-vendor ROMs do not implement that page, so fall back to the notification access list.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS).apply {
                        putExtra(
                            Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                            ComponentName(
                                this@MainActivity,
                                TransactionScannerService::class.java,
                            ).flattenToString(),
                        )
                    },
                )
                return
            } catch (e: Exception) {
                Log.w("KashewNotif", "Listener detail settings unavailable, falling back", e)
            }
        }
        try {
            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
        } catch (e: Exception) {
            Log.e("KashewNotif", "Failed to open notification access settings", e)
        }
    }

    /**
     * Asks the system to rebind the notification listener service.
     *
     * HyperOS/MIUI aggressive power saving and background cleanup can unbind the listener service without revoking
     * "Notification access", and restarting the app will not rebind it automatically. requestRebind() is the
     * official recovery entry point, and is safer than the old "disable -> enable component" approach (which on some ROMs loses the access too).
     */
    private fun requestNotificationListenerRebind(result: MethodChannel.Result) {
        Thread {
            val success = TransactionScannerService.requestRebindNow(this)
            runOnUiThread { result.success(success) }
        }.start()
    }

    /**
     * When a plain requestRebind did not recover, do a full reconnect: "request unbind -> rebind immediately".
     * Does not alter notification access; unavailable below API 34, returns false so the caller can prompt the user.
     */
    private fun forceRebindNotificationListener(result: MethodChannel.Result) {
        Thread {
            val success = TransactionScannerService.forceRebindNow(this)
            runOnUiThread { result.success(success) }
        }.start()
    }
}
