package com.hopefoundation.thanal

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity is required for fingerprint unlock (local_auth).
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createAlertChannel()
    }

    // Push notifications arrive on this channel (the id must match the one in
    // AndroidManifest.xml and the send-push Edge Function). High importance =
    // the banner drops down from the top with a sound, like a message.
    private fun createAlertChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "thanal_alerts",
            "Care alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Urgent handover notes and other things that need someone now"
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
