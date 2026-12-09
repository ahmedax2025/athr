package com.atharlayanqati.athr

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File

class AthrAdhanService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var autoStopRunnable: Runnable? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopEverything()
            return START_NOT_STICKY
        }

        val notifId = intent?.getIntExtra(EXTRA_NOTIF_ID, DEFAULT_NOTIF_ID) ?: DEFAULT_NOTIF_ID
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "حان الآن وقت الصلاة"
        val body = intent?.getStringExtra(EXTRA_BODY) ?: "حيّ على الصلاة · أثر لا ينقطع"
        val audioPath = intent?.getStringExtra(EXTRA_AUDIO_PATH)
        val playMode = intent?.getStringExtra(EXTRA_PLAY_MODE) ?: "full"
        val isPreview = intent?.getBooleanExtra(EXTRA_IS_PREVIEW, false) ?: false

        AthrNotificationHelper.ensureChannels(this)
        val isVerse = audioPath?.startsWith("raw://") == true
        val notification = buildForegroundNotification(
            notifId,
            title,
            body,
            stopLabel = if (isVerse) "إيقاف التلاوة" else "إيقاف الأذان"
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    notifId,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(notifId, notification)
            }
        } catch (_: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (shouldPlayAudio(isPreview)) {
            startPlayback(audioPath, playMode, isPreview)
        } else {
            // Silent or DND active: keep notification up cleanly, release foreground lock after brief delay
            scheduleAutoStop(4_000L, keepNotification = true, notifId = notifId, notification = notification)
        }

        return START_NOT_STICKY
    }

    private fun buildForegroundNotification(
        notifId: Int,
        title: String,
        body: String,
        stopLabel: String = "إيقاف الأذان"
    ): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("postAdhanPrayer", title)
        }
        val contentPi = PendingIntent.getActivity(
            this,
            notifId,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, AthrActionReceiver::class.java).apply {
            action = AthrActionReceiver.ACTION_STOP_ADHAN
            putExtra("notifId", notifId)
        }
        val stopPi = PendingIntent.getBroadcast(
            this,
            notifId + 91000,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val largeIcon = AthrNotificationHelper.buildLargeAppIcon(this)
        return NotificationCompat.Builder(this, AthrNotificationHelper.CHANNEL_ADHAN_PLAYBACK)
            .setSmallIcon(R.drawable.ic_stat_athr)
            .setColor(0xFF13383F.toInt())
            .apply { if (largeIcon != null) setLargeIcon(largeIcon) }
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(contentPi)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setSilent(true)
            .setOngoing(false)
            .addAction(0, stopLabel, stopPi)
            .build()
    }

    private fun acquirePlaybackWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "athr:adhanPlayback").apply {
                setReferenceCounted(false)
                acquire(310_000L)
            }
        } catch (_: Exception) {
        }
    }

    private fun releasePlaybackWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {
        }
        wakeLock = null
    }

    private fun shouldPlayAudio(isPreview: Boolean): Boolean {
        if (isPreview) return true
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (am.ringerMode == AudioManager.RINGER_MODE_SILENT) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
            ) {
                return false
            }
        }
        return true
    }

    private fun startPlayback(audioPath: String?, playMode: String, isPreview: Boolean) {
        releasePlayer()
        acquirePlaybackWakeLock()
        requestAudioFocus()

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val isRawVerse = audioPath == "raw://fajr_tahajjud_qatami"
        val localFile = if (isRawVerse) null else audioPath?.takeIf { it.isNotBlank() }?.let { File(it) }
        try {
            val mp = MediaPlayer().apply {
                setAudioAttributes(attrs)
                if (isRawVerse) {
                    val uri = android.net.Uri.parse(
                        "android.resource://$packageName/${R.raw.fajr_tahajjud_qatami}"
                    )
                    setDataSource(applicationContext, uri)
                } else if (localFile != null && localFile.exists() && localFile.length() > 4096L) {
                    setDataSource(localFile.absolutePath)
                } else {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    setDataSource(applicationContext, uri)
                }
                isLooping = false
                setOnCompletionListener {
                    stopEverything()
                }
                setOnErrorListener { _, _, _ ->
                    stopEverything()
                    true
                }
                prepare()
                start()
            }
            mediaPlayer = mp

            if (playMode == "short") {
                scheduleAutoStop(18_000L)
            } else {
                // Full Adhan (both live & preview): play until completion with 5-minute safety ceiling
                scheduleAutoStop(300_000L)
            }
        } catch (_: Exception) {
            try {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                RingtoneManager.getRingtone(this, uri)?.play()
            } catch (_: Exception) {
            }
            scheduleAutoStop(4_000L)
        }
    }

    private fun scheduleAutoStop(
        delayMs: Long,
        keepNotification: Boolean = false,
        notifId: Int = DEFAULT_NOTIF_ID,
        notification: Notification? = null
    ) {
        autoStopRunnable?.let { mainHandler.removeCallbacks(it) }
        val r = Runnable {
            if (keepNotification && notification != null) {
                releasePlayer()
                abandonAudioFocus()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_DETACH)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(false)
                }
                stopSelf()
            } else {
                stopEverything()
            }
        }
        autoStopRunnable = r
        mainHandler.postDelayed(r, delayMs)
    }

    private fun requestAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .build()
            audioFocusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun abandonAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { am.abandonAudioFocusRequest(it) }
            audioFocusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
    }

    private fun releasePlayer() {
        autoStopRunnable?.let { mainHandler.removeCallbacks(it) }
        autoStopRunnable = null
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.reset()
                it.release()
            }
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    private fun stopEverything() {
        releasePlayer()
        releasePlaybackWakeLock()
        abandonAudioFocus()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        releasePlayer()
        releasePlaybackWakeLock()
        abandonAudioFocus()
        super.onDestroy()
    }

    companion object {
        const val ACTION_STOP = "com.atharlayanqati.athr.INTERNAL_STOP_ADHAN"
        const val EXTRA_NOTIF_ID = "notifId"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_AUDIO_PATH = "audioPath"
        const val EXTRA_PLAY_MODE = "playMode"
        const val EXTRA_IS_PREVIEW = "isPreview"
        const val DEFAULT_NOTIF_ID = 88401

        fun start(
            context: Context,
            notifId: Int,
            title: String,
            body: String,
            audioPath: String?,
            playMode: String,
            isPreview: Boolean
        ) {
            val intent = Intent(context, AthrAdhanService::class.java).apply {
                putExtra(EXTRA_NOTIF_ID, notifId)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_AUDIO_PATH, audioPath)
                putExtra(EXTRA_PLAY_MODE, playMode)
                putExtra(EXTRA_IS_PREVIEW, isPreview)
            }
            try {
                ContextCompat.startForegroundService(context, intent)
            } catch (_: Exception) {
                AthrNotificationHelper.showNotification(
                    context,
                    notifId,
                    title,
                    body,
                    "athr_prayer_adhan",
                    true
                )
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, AthrAdhanService::class.java))
            } catch (_: Exception) {
            }
        }
    }
}
