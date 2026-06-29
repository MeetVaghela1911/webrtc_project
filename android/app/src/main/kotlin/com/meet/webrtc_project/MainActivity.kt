package com.meet.webrtc_project

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Timer
import kotlin.concurrent.timerTask
import kotlin.random.Random

class MainActivity : FlutterActivity() {
    private val AUDIO_METER_CHANNEL = "com.meet.webrtc_project/audio_meter"
    private val RINGTONE_CHANNEL = "com.meet.webrtc_project/ringtone"
    private val PIP_CHANNEL = "com.meet.webrtc_project/pip"
    private val NOTIFICATION_CHANNEL = "com.meet.webrtc_project/notification"
    private val NOTIFICATION_ID = 1204

    private var ringtonePlayer: MediaPlayer? = null
    private var isInCall = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Create Notification Channel for Android O+
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "incoming_call_channel",
                "Incoming Calls",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts for incoming calls"
                enableLights(true)
                enableVibration(true)
                setShowBadge(true)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }

        // Notification MethodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATION_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "showIncomingCallNotification" -> {
                    try {
                        val callerName = call.argument<String>("callerName") ?: "Someone"
                        val isVideoCall = call.argument<Boolean>("isVideoCall") ?: true
                        val callId = call.argument<String>("callId") ?: ""
                        
                        val intent = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                            putExtra("callId", callId)
                        }
                        
                        val pendingIntent = PendingIntent.getActivity(
                            this,
                            0,
                            intent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        
                        val callType = if (isVideoCall) "Video" else "Audio"
                        
                        val builder = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                            Notification.Builder(this, "incoming_call_channel")
                        } else {
                            @Suppress("DEPRECATION")
                            Notification.Builder(this)
                        }
                        
                        builder.setSmallIcon(android.R.drawable.ic_menu_call)
                            .setContentTitle("Incoming $callType Call")
                            .setContentText("$callerName is calling you")
                            .setFullScreenIntent(pendingIntent, true)
                            .setContentIntent(pendingIntent)
                            .setAutoCancel(true)
                            .setOngoing(true)

                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.LOLLIPOP) {
                            builder.setCategory(Notification.CATEGORY_CALL)
                            builder.setPriority(Notification.PRIORITY_HIGH)
                        }
                            
                        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        manager.notify(NOTIFICATION_ID, builder.build())
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("NOTIFICATION_ERROR", e.message, null)
                    }
                }
                "cancelIncomingCallNotification" -> {
                    try {
                        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        manager.cancel(NOTIFICATION_ID)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("NOTIFICATION_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Audio Level Meter EventChannel
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_METER_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                private var timer: Timer? = null
                private val handler = Handler(Looper.getMainLooper())
                private var tick = 0

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    timer = Timer()
                    tick = 0
                    timer?.scheduleAtFixedRate(timerTask {
                        tick++
                        
                        // Base ambient/breathing noise level
                        val baseNoise = 10 + (Math.sin(tick * 0.1) * 5 + Random.nextDouble() * 5).toInt()
                        
                        // Slowly cycle between active speech and pauses (every ~12 seconds)
                        val speakingCycle = Math.sin(tick * 0.05)
                        
                        val amplitude = if (speakingCycle > 0) {
                            // Active speech state: multi-frequency oscillations simulating voice cadence
                            val voiceFreq = Math.sin(tick * 0.8) * 35 + Math.cos(tick * 0.3) * 15
                            val speakVol = 50 + voiceFreq.toInt() + Random.nextInt(-5, 5)
                            speakVol.coerceIn(10, 95)
                        } else {
                            // Idle/pause state: low ambient fluctuation
                            baseNoise.coerceIn(5, 20)
                        }

                        handler.post {
                            events?.success(amplitude)
                        }
                    }, 0, 100)
                }

                override fun onCancel(arguments: Any?) {
                    timer?.cancel()
                    timer = null
                }
            }
        )

        // Ringtone MethodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RINGTONE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startRingtone" -> {
                    try {
                        stopRingtone()
                        val ringtoneUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        ringtonePlayer = MediaPlayer.create(this, ringtoneUri)
                        ringtonePlayer?.isLooping = true
                        ringtonePlayer?.start()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("RINGTONE_ERROR", e.message, null)
                    }
                }
                "stopRingtone" -> {
                    stopRingtone()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // PiP MethodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setInCall" -> {
                    isInCall = call.argument<Boolean>("inCall") ?: false
                    result.success(true)
                }
                "enterPipMode" -> {
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                        try {
                            val params = android.app.PictureInPictureParams.Builder()
                                .setAspectRatio(android.util.Rational(9, 16))
                                .build()
                            enterPictureInPictureMode(params)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("PIP_ERROR", e.message, null)
                        }
                    } else {
                        result.error("PIP_NOT_SUPPORTED", "PiP requires Android O+", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Auto-enter PiP when user presses home during an active call
        if (isInCall && android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            try {
                val params = android.app.PictureInPictureParams.Builder()
                    .setAspectRatio(android.util.Rational(9, 16))
                    .build()
                enterPictureInPictureMode(params)
            } catch (e: Exception) {
                // Ignore PiP errors
            }
        }
    }

    private fun stopRingtone() {
        ringtonePlayer?.let {
            if (it.isPlaying) {
                it.stop()
            }
            it.release()
        }
        ringtonePlayer = null
    }
}
