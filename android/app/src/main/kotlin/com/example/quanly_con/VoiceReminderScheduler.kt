package com.example.quanly_con

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/** Stores task reminders so Android can restore them after a reboot. */
object VoiceReminderScheduler {
    private const val PREFS = "nhac_con_voice_reminders"
    private const val KEY_EVENTS = "scheduled_events"
    private const val ACTION_REMINDER = "com.example.quanly_con.ACTION_VOICE_REMINDER"

    @Synchronized
    fun schedule(
        context: Context,
        eventId: String,
        taskId: String,
        triggerAtMillis: Long,
        title: String,
        message: String
    ) {
        cancelEvent(context, eventId)
        if (triggerAtMillis <= System.currentTimeMillis()) return

        val event = JSONObject().apply {
            put("eventId", eventId)
            put("taskId", taskId)
            put("triggerAtMillis", triggerAtMillis)
            put("title", title)
            put("message", message)
        }
        val events = readEvents(context)
        events.put(event)
        writeEvents(context, events)
        scheduleAlarm(context, event)
    }

    @Synchronized
    fun cancelEvent(context: Context, eventId: String) {
        val events = readEvents(context)
        val updated = JSONArray()
        for (index in 0 until events.length()) {
            val event = events.optJSONObject(index) ?: continue
            if (event.optString("eventId") == eventId) {
                cancelAlarm(context, eventId)
            } else {
                updated.put(event)
            }
        }
        writeEvents(context, updated)
    }

    @Synchronized
    fun cancelTask(context: Context, taskId: String) {
        val events = readEvents(context)
        val updated = JSONArray()
        for (index in 0 until events.length()) {
            val event = events.optJSONObject(index) ?: continue
            if (event.optString("taskId") == taskId) {
                cancelAlarm(context, event.optString("eventId"))
            } else {
                updated.put(event)
            }
        }
        writeEvents(context, updated)
    }

    @Synchronized
    fun cancelAll(context: Context) {
        val events = readEvents(context)
        for (index in 0 until events.length()) {
            val event = events.optJSONObject(index) ?: continue
            cancelAlarm(context, event.optString("eventId"))
        }
        writeEvents(context, JSONArray())
    }

    fun hasExactAlarmPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return manager.canScheduleExactAlarms()
    }

    @Synchronized
    fun restoreAfterBoot(context: Context) {
        val events = readEvents(context)
        val now = System.currentTimeMillis()
        for (index in 0 until events.length()) {
            val event = events.optJSONObject(index) ?: continue
            if (event.optLong("triggerAtMillis") > now) {
                scheduleAlarm(context, event)
            }
        }
    }

    private fun scheduleAlarm(context: Context, event: JSONObject) {
        val eventId = event.optString("eventId")
        val triggerAt = event.optLong("triggerAtMillis")
        if (eventId.isBlank() || triggerAt <= System.currentTimeMillis()) return
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = reminderPendingIntent(context, eventId, event)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                if (hasExactAlarmPermission(context)) {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
                } else {
                    // Best-effort fallback. Android may defer this while the device is idle.
                    manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
                }
            } else {
                manager.setExact(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
            } else {
                manager.set(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
            }
        }
    }

    private fun reminderPendingIntent(context: Context, eventId: String, event: JSONObject): PendingIntent {
        val intent = Intent(context, VoiceReminderReceiver::class.java).apply {
            action = ACTION_REMINDER
            data = Uri.parse("nhaccon://voice-reminder/${Uri.encode(eventId)}")
            putExtra("eventId", eventId)
            putExtra("title", event.optString("title", "NHẮC CON"))
            putExtra("message", event.optString("message", "Đã đến giờ thực hiện nhiệm vụ."))
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, 0, intent, flags)
    }

    private fun cancelAlarm(context: Context, eventId: String) {
        if (eventId.isBlank()) return
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, VoiceReminderReceiver::class.java).apply {
            action = ACTION_REMINDER
            data = Uri.parse("nhaccon://voice-reminder/${Uri.encode(eventId)}")
        }
        val flags = PendingIntent.FLAG_NO_CREATE or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pendingIntent = PendingIntent.getBroadcast(context, 0, intent, flags)
        if (pendingIntent != null) {
            manager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    private fun readEvents(context: Context): JSONArray {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_EVENTS, "[]") ?: "[]"
        return try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
    }

    private fun writeEvents(context: Context, events: JSONArray) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_EVENTS, events.toString()).apply()
    }
}
