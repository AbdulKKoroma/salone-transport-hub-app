package com.example.salone_transport_hub

import android.app.*
import android.content.*
import android.os.Build
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class RideAlerts : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val owner = getSharedPreferences("rideAlerts", MODE_PRIVATE).getString("owner", null) ?: return
        if (message.data["owner"] != owner) return
        val event = message.data["event"]?.toLongOrNull() ?: return
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(
            NotificationChannel("ride_updates", "Ride updates", NotificationManager.IMPORTANCE_HIGH))
        val intent = Intent(this, MainActivity::class.java).apply {
            action = "salone.alert.$event"
            putExtra("event", event)
            putExtra("owner", owner)
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pending = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        val builder = if(Build.VERSION.SDK_INT >= 26) Notification.Builder(this,"ride_updates") else Notification.Builder(this)
        val alert=builder.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Salone Hub").setContentText("Open your account to view a transport update.")
            .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(pending).setAutoCancel(true).build()
        if(Build.VERSION.SDK_INT < 33 || checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED)
            manager.notify("ride",event.hashCode(),alert)
    }
}
