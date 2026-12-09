package com.atharlayanqati.athr

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class AthrAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wl = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "athr:alarmWake")?.apply {
            setReferenceCounted(false)
            acquire(8_000L)
        }
        try {
            val id = intent.getIntExtra("id", 100)
            val title = intent.getStringExtra("title") ?: "أثر لا ينقطع"
            val body = intent.getStringExtra("body") ?: ""
            val channelId = intent.getStringExtra("channelId") ?: AthrNotificationHelper.CHANNEL_GENERAL
            val playSound = intent.getBooleanExtra("playSound", false)
            val kind = intent.getStringExtra("kind") ?: "general"
            val prayerName = intent.getStringExtra("prayerName")
            val audioPath = intent.getStringExtra("audioPath")
            val muezzinId = intent.getStringExtra("muezzinId")
            val playMode = intent.getStringExtra("playMode") ?: "full"
            val dayKey = intent.getStringExtra("dayKey")
                ?: SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val nextPrayerMillis = intent.getLongExtra("nextPrayerMillis", -1L)
            val snoozeCount = intent.getIntExtra("snoozeCount", 0)
            val isTest = intent.getBooleanExtra("isTest", false)
            val triggerAtMillis = intent.getLongExtra("triggerAtMillis", -1L)
            // Allow up to 10 minutes of OS wake jitter before considering an alarm stale
            // (previously 2 minutes silently dropped Adhan on OEM Doze wakeups).
            val isStale = !isTest && triggerAtMillis > 0L &&
                (System.currentTimeMillis() - triggerAtMillis) > 600_000L

            when (kind) {
                "adhan" -> {
                    if ((playSound || isTest) && !isStale) {
                        val resolvedAudio = AthrNotificationHelper.resolveLocalAudioPath(context, audioPath, muezzinId)
                        AthrAdhanService.start(
                            context = context,
                            notifId = id,
                            title = title,
                            body = body,
                            audioPath = resolvedAudio,
                            playMode = playMode,
                            isPreview = isTest
                        )
                    } else {
                        AthrNotificationHelper.showNotification(
                            context = context,
                            id = id,
                            title = title,
                            body = body,
                            channelId = AthrNotificationHelper.CHANNEL_ADHAN,
                            playSound = false
                        )
                    }
                }

                "pre_prayer" -> {
                    if (!isStale) {
                        AthrNotificationHelper.showNotification(
                            context = context,
                            id = id,
                            title = title,
                            body = body,
                            channelId = AthrNotificationHelper.CHANNEL_PRE_PRAYER,
                            playSound = true
                        )
                    }
                }

                "fajr_verse" -> {
                    if (!isStale) {
                        AthrAdhanService.start(
                            context = context,
                            notifId = id,
                            title = title,
                            body = body,
                            audioPath = "raw://fajr_tahajjud_qatami",
                            playMode = "full",
                            isPreview = isTest
                        )
                    }
                }

                "followup" -> {
                    AthrNotificationHelper.showPrayerFollowupNotification(
                        context = context,
                        id = id,
                        title = title,
                        body = body,
                        prayerName = prayerName ?: "الصلاة",
                        dayKey = dayKey,
                        nextPrayerMillis = nextPrayerMillis,
                        snoozeCount = snoozeCount,
                        playSound = playSound
                    )
                }

                else -> {
                    AthrNotificationHelper.showNotification(
                        context = context,
                        id = id,
                        title = title,
                        body = body,
                        channelId = channelId,
                        playSound = playSound
                    )
                }
            }
        } finally {
            try {
                if (wl?.isHeld == true) wl.release()
            } catch (_: Exception) {
            }
        }
    }
}
