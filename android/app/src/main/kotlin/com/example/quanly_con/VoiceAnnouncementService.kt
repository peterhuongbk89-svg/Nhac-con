package com.example.quanly_con

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/** Short-lived foreground service used only while a scheduled announcement is spoken. */
class VoiceAnnouncementService : Service(), TextToSpeech.OnInitListener {
    private var textToSpeech: TextToSpeech? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var messageToSpeak: String = ""
    private var utteranceStarted = false

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra("title") ?: "NHẮC CON"
        messageToSpeak = intent?.getStringExtra("message") ?: "Đã đến giờ thực hiện nhiệm vụ."
        ensureNotificationChannel()
        startForegroundCompat(buildServiceNotification(title))
        acquireWakeLock()
        textToSpeech?.shutdown()
        utteranceStarted = false
        textToSpeech = TextToSpeech(applicationContext, this)
        Handler(Looper.getMainLooper()).postDelayed({
            if (!utteranceStarted) stopThisService()
        }, 45000)
        return START_NOT_STICKY
    }

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) {
            stopThisService()
            return
        }
        val engine = textToSpeech ?: run { stopThisService(); return }
        engine.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build()
        )
        val vietnameseStatus = engine.setLanguage(Locale("vi", "VN"))
        if (vietnameseStatus == TextToSpeech.LANG_MISSING_DATA || vietnameseStatus == TextToSpeech.LANG_NOT_SUPPORTED) {
            postFallbackNotification(this, "Chưa có giọng đọc tiếng Việt", "Hãy cài dữ liệu giọng nói tiếng Việt trong cài đặt Text-to-Speech của Android để NHẮC CON có thể đọc lời nhắc.")
            stopThisService()
            return
        }
        engine.setSpeechRate(0.95f)
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) { utteranceStarted = true }
            override fun onDone(utteranceId: String?) { stopThisService() }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) { stopThisService() }
            override fun onError(utteranceId: String?, errorCode: Int) { stopThisService() }
        })
        val result = engine.speak(messageToSpeak, TextToSpeech.QUEUE_FLUSH, null, "nhac-con-${System.currentTimeMillis()}")
        if (result == TextToSpeech.ERROR) stopThisService()
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun acquireWakeLock() {
        try {
            val power = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NHAC_CON:VoiceReminder")
            wakeLock?.acquire(50000L)
        } catch (_: Exception) { }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(CHANNEL_ID, "Phát lời nhắc NHẮC CON", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Trạng thái phát lời nhắc bằng giọng nói."
                setSound(null, null)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildServiceNotification(title: String): Notification {
        val openApp = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("NHẮC CON đang đọc lời nhắc")
            .setContentText(title)
            .setContentIntent(openApp)
            .setOngoing(false)
            .build()
    }

    private fun stopThisService() {
        try { textToSpeech?.stop() } catch (_: Exception) { }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        try { textToSpeech?.stop(); textToSpeech?.shutdown() } catch (_: Exception) { }
        textToSpeech = null
        try { if (wakeLock?.isHeld == true) wakeLock?.release() } catch (_: Exception) { }
        wakeLock = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val CHANNEL_ID = "nhac_con_voice_playback"
        private const val FALLBACK_CHANNEL_ID = "nhac_con_voice_fallback"
        private const val NOTIFICATION_ID = 951

        fun start(context: Context, title: String, message: String) {
            val intent = Intent(context, VoiceAnnouncementService::class.java).apply {
                putExtra("title", title)
                putExtra("message", message)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent) else context.startService(intent)
        }

        fun postFallbackNotification(context: Context, title: String, message: String) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(NotificationChannel(FALLBACK_CHANNEL_ID, "Thông báo dự phòng NHẮC CON", NotificationManager.IMPORTANCE_HIGH))
            }
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, FALLBACK_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            val notification = builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(Notification.BigTextStyle().bigText(message))
                .setAutoCancel(true)
                .build()
            manager.notify((System.currentTimeMillis() % Int.MAX_VALUE).toInt(), notification)
        }
    }
}
