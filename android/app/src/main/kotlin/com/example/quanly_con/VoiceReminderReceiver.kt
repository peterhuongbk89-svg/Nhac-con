package com.example.quanly_con

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class VoiceReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val eventId = intent.getStringExtra("eventId") ?: return
        val title = intent.getStringExtra("title") ?: "NHẮC CON"
        val message = intent.getStringExtra("message") ?: "Đã đến giờ thực hiện nhiệm vụ."
        VoiceReminderScheduler.cancelEvent(context, eventId)

        val serviceIntent = Intent(context, VoiceAnnouncementService::class.java).apply {
            putExtra("title", title)
            putExtra("message", message)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (_: Exception) {
            VoiceAnnouncementService.postFallbackNotification(context, title, message)
        }
    }
}
