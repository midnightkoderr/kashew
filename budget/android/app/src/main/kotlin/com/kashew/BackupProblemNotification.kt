package com.kashew

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/** Tells the user that automatic backups don't work, which nobody notices otherwise */
object BackupProblemNotification {
    private const val CHANNEL_ID = "backup_problems"
    private const val NOTIFICATION_ID = 912

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun show(context: Context) {
        try {
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager(context).createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID, context.getString(R.string.backup_problem_channel),
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            val text = context.getString(R.string.backup_problem_text)
            val openApp = PendingIntent.getActivity(
                context, NOTIFICATION_ID, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            builder.setSmallIcon(R.drawable.notification_icon_android2)
                .setContentTitle(context.getString(R.string.backup_problem_title))
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setContentIntent(openApp)
                .setAutoCancel(true)
            manager(context).notify(NOTIFICATION_ID, builder.build())
        } catch (e: Exception) {
            // The result is also shown in the backup settings
            Log.w("KashewAutoBackup", "Could not show the backup problem", e)
        }
    }

    fun cancel(context: Context) = manager(context).cancel(NOTIFICATION_ID)
}
