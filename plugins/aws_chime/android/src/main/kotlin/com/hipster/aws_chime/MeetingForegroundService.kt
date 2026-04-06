package com.hipster.aws_chime

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * Foreground service that keeps the process alive while a Chime meeting is
 * active. Without this, Android suspends the app when backgrounded, which
 * silences the Chime audio client.
 *
 * Lives inside the plugin so the host app needs zero boilerplate. The service
 * is declared in the plugin's AndroidManifest.xml — Android's manifest merger
 * folds it into the final app manifest automatically at build time.
 *
 * Started by [AwsChimePlugin] when a session begins, stopped on teardown.
 */
class MeetingForegroundService : Service() {

    companion object {
        const val CHANNEL_ID      = "hipster_call_channel"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START    = "com.hipster.MEETING_START"
        const val ACTION_STOP     = "com.hipster.MEETING_STOP"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> startForeground(NOTIFICATION_ID, buildNotification())
            ACTION_STOP  -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
        }
        return START_STICKY
    }

    // ── Notification helpers ──────────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Call in Progress",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shown while a hipster meeting call is active"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        // Resolve the host app's launch activity without coupling to its class name.
        val openAppIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?.apply { flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP }
            ?: Intent()

        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pendingIntent = PendingIntent.getActivity(this, 0, openAppIntent, pendingFlags)

        // Use the host app's launcher icon — no dependency on its R class needed.
        val appIconRes = applicationInfo.icon

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Call in progress")
            .setContentText("hipster – tap to return to the call")
            .setSmallIcon(appIconRes)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}
