package com.example.quanly_con

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "FamilyVoice"
        private const val RECORD_AUDIO_REQUEST = 7401
    }

    private val channelName = "nhac_con/voice_reminders"
    private val familyVoiceChannelName = "nhac_con/family_voice"

    private var audioRecorder: MediaRecorder? = null
    private var recordingOutputPath: String? = null
    private var audioPlayer: MediaPlayer? = null
    private var playbackOutputPath: String? = null

    private var pendingRecordingPermission: MethodChannel.Result? = null
    private var familyVoiceChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "hasExactAlarmPermission" -> {
                            result.success(VoiceReminderScheduler.hasExactAlarmPermission(this))
                        }

                        "requestExactAlarmPermission" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                                !VoiceReminderScheduler.hasExactAlarmPermission(this)
                            ) {
                                val requestIntent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(requestIntent)
                            }
                            result.success(null)
                        }

                        "scheduleReminder" -> {
                            val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                            val eventId = args["eventId"] as? String
                            val taskId = args["taskId"] as? String
                            val triggerAt = (args["triggerAtMillis"] as? Number)?.toLong()
                            val title = args["title"] as? String ?: "NHẮC CON"
                            val message = args["message"] as? String
                            if (eventId.isNullOrBlank() || taskId.isNullOrBlank() ||
                                triggerAt == null || message.isNullOrBlank()
                            ) {
                                result.error(
                                    "INVALID_ARGUMENT",
                                    "Thiếu thông tin lịch nhắc giọng nói.",
                                    null
                                )
                            } else {
                                VoiceReminderScheduler.schedule(
                                    this, eventId, taskId, triggerAt, title, message
                                )
                                result.success(null)
                            }
                        }

                        "cancelTaskReminders" -> {
                            val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                            val taskId = args["taskId"] as? String
                            if (taskId.isNullOrBlank()) {
                                result.error("INVALID_ARGUMENT", "Thiếu mã nhiệm vụ.", null)
                            } else {
                                VoiceReminderScheduler.cancelTask(this, taskId)
                                result.success(null)
                            }
                        }

                        "cancelAllReminders" -> {
                            VoiceReminderScheduler.cancelAll(this)
                            result.success(null)
                        }

                        "speakNow" -> {
                            val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                            val title = args["title"] as? String ?: "NHẮC CON"
                            val message = args["message"] as? String
                            if (message.isNullOrBlank()) {
                                result.error("INVALID_ARGUMENT", "Nội dung cần đọc đang trống.", null)
                            } else {
                                VoiceAnnouncementService.start(this, title, message)
                                result.success(null)
                            }
                        }

                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    Log.e(TAG, "Voice reminder method failed: ${call.method}", error)
                    result.error("VOICE_REMINDER_ERROR", error.message, null)
                }
            }

        familyVoiceChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            familyVoiceChannelName
        )
        familyVoiceChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                "requestRecordingPermission" -> requestRecordingPermission(result)
                "startRecording" -> startFamilyVoiceRecording(result)
                "stopRecording" -> stopFamilyVoiceRecording(result)

                "playRecording" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val path = args["path"] as? String
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Đường dẫn bản ghi không hợp lệ.", null)
                    } else {
                        startFamilyVoicePlayback(path, result)
                    }
                }

                "stopPlayback" -> {
                    stopCurrentPlayback(notifyFlutter = true)
                    result.success(null)
                }

                "getPlaybackProgress" -> {
                    result.success(getPlaybackProgress())
                }

                "deleteRecordingFile" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val path = args["path"] as? String
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Đường dẫn tệp không hợp lệ.", null)
                    } else {
                        if (playbackOutputPath == path) {
                            stopCurrentPlayback(notifyFlutter = true)
                        }
                        val deleted = File(path).delete()
                        Log.i(TAG, "Delete recording: path=$path deleted=$deleted")
                        result.success(deleted)
                    }
                }

                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                Log.e(TAG, "Family Voice method failed: ${call.method}", error)
                result.error(
                    "FAMILY_VOICE_ERROR",
                    error.message ?: "Có lỗi trong xử lý giọng nói gia đình.",
                    null
                )
            }
        }
    }

    private fun requestRecordingPermission(result: MethodChannel.Result) {
        if (
            ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }

        if (pendingRecordingPermission != null) {
            result.error(
                "PERMISSION_REQUEST_PENDING",
                "Đang chờ xác nhận quyền micro.",
                null
            )
            return
        }

        pendingRecordingPermission = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            RECORD_AUDIO_REQUEST
        )
    }

    private fun startFamilyVoiceRecording(result: MethodChannel.Result) {
        if (
            ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("NO_MIC_PERMISSION", "Chưa được cấp quyền sử dụng micro.", null)
            return
        }

        if (audioRecorder != null) {
            result.error("ALREADY_RECORDING", "Đang có bản ghi chưa kết thúc.", null)
            return
        }

        // Không để phát và ghi âm cùng lúc trên emulator, tránh xung đột audio input/output.
        stopCurrentPlayback(notifyFlutter = true)

        var recorder: MediaRecorder? = null
        var output: File? = null
        try {
            val voiceDir = File(filesDir, "family_voice")
            if (!voiceDir.exists() && !voiceDir.mkdirs()) {
                throw IllegalStateException("Không tạo được thư mục lưu bản ghi.")
            }

            output = File(voiceDir, "voice_${System.currentTimeMillis()}.m4a")
            recorder = createMediaRecorder()
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setAudioChannels(1)
            recorder.setAudioEncodingBitRate(128000)
            recorder.setAudioSamplingRate(44100)
            recorder.setOutputFile(output.absolutePath)
            recorder.prepare()
            recorder.start()

            audioRecorder = recorder
            recordingOutputPath = output.absolutePath
            Log.i(
                TAG,
                "Recording started: path=${output.absolutePath}, " +
                    "micPermission=granted, source=MIC, format=MPEG_4/AAC"
            )
            result.success(output.absolutePath)
        } catch (error: Exception) {
            try {
                recorder?.reset()
            } catch (_: Exception) {
            }
            try {
                recorder?.release()
            } catch (_: Exception) {
            }
            output?.delete()
            audioRecorder = null
            recordingOutputPath = null
            Log.e(TAG, "Unable to start family voice recording", error)
            result.error("START_RECORDING_FAILED", error.message ?: "Không thể bắt đầu ghi âm.", null)
        }
    }

    private fun stopFamilyVoiceRecording(result: MethodChannel.Result) {
        val recorder = audioRecorder
        val path = recordingOutputPath
        if (recorder == null || path == null) {
            result.error("NOT_RECORDING", "Không có bản ghi đang chạy.", null)
            return
        }

        var stopError: Exception? = null
        try {
            recorder.stop()
        } catch (error: Exception) {
            stopError = error
        } finally {
            try {
                recorder.reset()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            audioRecorder = null
            recordingOutputPath = null
        }

        if (stopError != null) {
            File(path).delete()
            Log.e(TAG, "MediaRecorder.stop() failed for $path", stopError)
            result.error(
                "STOP_RECORDING_FAILED",
                stopError.message ?: "Bản ghi chưa có dữ liệu âm thanh hợp lệ.",
                null
            )
            return
        }

        val output = File(path)
        if (!output.exists() || output.length() <= 0L) {
            output.delete()
            result.error("EMPTY_RECORDING", "Tệp ghi âm không có dữ liệu.", null)
            return
        }

        Log.i(TAG, "Recording saved: path=$path bytes=${output.length()}")
        result.success(path)
    }

    private fun startFamilyVoicePlayback(path: String, result: MethodChannel.Result) {
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            result.error("FILE_NOT_FOUND", "Không tìm thấy tệp ghi âm.", null)
            return
        }
        if (file.length() <= 0L) {
            result.error("EMPTY_RECORDING", "Tệp ghi âm đang rỗng.", null)
            return
        }

        stopCurrentPlayback(notifyFlutter = false)

        val player = MediaPlayer()
        audioPlayer = player
        playbackOutputPath = file.absolutePath

        try {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            player.setVolume(1.0f, 1.0f)

            player.setOnPreparedListener { preparedPlayer ->
                if (audioPlayer !== preparedPlayer) {
                    try {
                        preparedPlayer.release()
                    } catch (_: Exception) {
                    }
                    return@setOnPreparedListener
                }

                try {
                    preparedPlayer.start()
                    val duration = try {
                        preparedPlayer.duration.coerceAtLeast(0)
                    } catch (_: Exception) {
                        0
                    }
                    Log.i(
                        TAG,
                        "Playback started: path=$path bytes=${file.length()} durationMs=$duration"
                    )
                    familyVoiceChannel?.invokeMethod(
                        "playbackStarted",
                        mapOf("path" to path, "durationMs" to duration)
                    )
                } catch (error: Exception) {
                    failPlayback(preparedPlayer, path, error.message ?: "Không thể bắt đầu phát.")
                }
            }

            player.setOnCompletionListener { completedPlayer ->
                if (audioPlayer === completedPlayer) {
                    audioPlayer = null
                    playbackOutputPath = null
                }
                try {
                    completedPlayer.release()
                } catch (_: Exception) {
                }
                Log.i(TAG, "Playback completed: path=$path")
                familyVoiceChannel?.invokeMethod(
                    "playbackCompleted",
                    mapOf("path" to path)
                )
            }

            player.setOnErrorListener { failedPlayer, what, extra ->
                failPlayback(
                    failedPlayer,
                    path,
                    "MediaPlayer error what=$what extra=$extra"
                )
                true
            }

            player.setDataSource(file.absolutePath)
            player.prepareAsync()
            result.success(null)
        } catch (error: Exception) {
            if (audioPlayer === player) {
                audioPlayer = null
                playbackOutputPath = null
            }
            try {
                player.reset()
            } catch (_: Exception) {
            }
            try {
                player.release()
            } catch (_: Exception) {
            }
            Log.e(TAG, "Unable to prepare playback for $path", error)
            result.error(
                "PLAYBACK_PREPARE_FAILED",
                error.message ?: "Không thể chuẩn bị phát tệp âm thanh.",
                null
            )
        }
    }

    private fun failPlayback(player: MediaPlayer, path: String, message: String) {
        if (audioPlayer === player) {
            audioPlayer = null
            playbackOutputPath = null
        }
        try {
            player.release()
        } catch (_: Exception) {
        }
        Log.e(TAG, "Playback failed: path=$path message=$message")
        familyVoiceChannel?.invokeMethod(
            "playbackError",
            mapOf("path" to path, "message" to message)
        )
    }

    private fun stopCurrentPlayback(notifyFlutter: Boolean) {
        val player = audioPlayer
        val oldPath = playbackOutputPath
        audioPlayer = null
        playbackOutputPath = null

        if (player != null) {
            try {
                if (player.isPlaying) player.stop()
            } catch (_: Exception) {
            }
            try {
                player.reset()
            } catch (_: Exception) {
            }
            try {
                player.release()
            } catch (_: Exception) {
            }
        }

        if (notifyFlutter) {
            familyVoiceChannel?.invokeMethod(
                "playbackStopped",
                mapOf("path" to oldPath)
            )
        }
    }

    private fun getPlaybackProgress(): Map<String, Any> {
        val player = audioPlayer ?: return mapOf(
            "positionMs" to 0,
            "durationMs" to 0,
            "isPlaying" to false
        )

        return try {
            mapOf(
                "positionMs" to player.currentPosition.coerceAtLeast(0),
                "durationMs" to player.duration.coerceAtLeast(0),
                "isPlaying" to player.isPlaying
            )
        } catch (_: IllegalStateException) {
            mapOf(
                "positionMs" to 0,
                "durationMs" to 0,
                "isPlaying" to false
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun createMediaRecorder(): MediaRecorder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(this)
        } else {
            MediaRecorder()
        }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == RECORD_AUDIO_REQUEST) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingRecordingPermission?.success(granted)
            pendingRecordingPermission = null
            Log.i(TAG, "Microphone permission result: granted=$granted")
        }
    }

    override fun onDestroy() {
        stopCurrentPlayback(notifyFlutter = false)

        val recorder = audioRecorder
        audioRecorder = null
        recordingOutputPath = null
        if (recorder != null) {
            try {
                recorder.stop()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
        }

        pendingRecordingPermission?.error(
            "ACTIVITY_DESTROYED",
            "Ứng dụng đóng trước khi quyền micro được xác nhận.",
            null
        )
        pendingRecordingPermission = null
        super.onDestroy()
    }
}
