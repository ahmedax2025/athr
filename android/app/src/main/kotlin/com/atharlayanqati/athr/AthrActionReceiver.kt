package com.atharlayanqati.athr

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class AthrActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra("notifId", 0)
        when (intent.action) {
            ACTION_STOP_ADHAN -> {
                AthrAdhanService.stop(context)
                if (notifId != 0) {
                    NotificationManagerCompat.from(context).cancel(notifId)
                }
            }

            ACTION_PRAYER_DONE -> {
                val prayerName = intent.getStringExtra("prayerName") ?: ""
                val dayKey = intent.getStringExtra("dayKey")
                    ?: SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
                if (prayerName.isNotBlank()) {
                    context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        .edit()
                        .putBoolean("flutter.prayer_${dayKey}_$prayerName", true)
                        .commit()
                }
                if (notifId != 0) {
                    NotificationManagerCompat.from(context).cancel(notifId)
                    cancelPendingSnooze(context, notifId + SNOOZE_ID_OFFSET)
                }
                if (prayerName.isNotBlank()) {
                    try {
                        val confirm = androidx.core.app.NotificationCompat.Builder(
                            context,
                            AthrNotificationHelper.CHANNEL_PRE_POST
                        )
                            .setSmallIcon(R.drawable.ic_stat_athr)
                            .setColor(0xFF0E4D57.toInt())
                            .setContentTitle("تقبّل الله صلاتك ✨")
                            .setContentText("تم تسجيل صلاة $prayerName — صليت الحمدلله")
                            .setSilent(true)
                            .setAutoCancel(true)
                            .setTimeoutAfter(3200L)
                            .build()
                        NotificationManagerCompat.from(context).notify(99890, confirm)
                    } catch (_: SecurityException) {
                    }
                }
            }

            ACTION_PRAYER_SNOOZE -> {
                val prayerName = intent.getStringExtra("prayerName") ?: "الصلاة"
                val dayKey = intent.getStringExtra("dayKey")
                    ?: SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
                val nextPrayerMillis = intent.getLongExtra("nextPrayerMillis", -1L)
                val snoozeCount = intent.getIntExtra("snoozeCount", 0)

                if (notifId != 0) {
                    NotificationManagerCompat.from(context).cancel(notifId)
                }

                // Do not exceed 3 snoozes, and stop cleanly before the next prayer enters
                val triggerAt = System.currentTimeMillis() + 15L * 60L * 1000L
                val beforeNextPrayer = nextPrayerMillis <= 0L || triggerAt < (nextPrayerMillis - 60_000L)
                if (snoozeCount < 3 && beforeNextPrayer) {
                    AthrNotificationHelper.scheduleFollowupSnooze(
                        context = context,
                        alarmId = (notifId + SNOOZE_ID_OFFSET),
                        triggerAtMillis = triggerAt,
                        prayerName = prayerName,
                        dayKey = dayKey,
                        nextPrayerMillis = nextPrayerMillis,
                        snoozeCount = snoozeCount + 1
                    )
                }
            }
        }
    }

    private fun cancelPendingSnooze(context: Context, alarmId: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            context,
            alarmId,
            Intent(context, AthrAlarmReceiver::class.java),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
    }

    companion object {
        const val ACTION_STOP_ADHAN = "com.atharlayanqati.athr.ACTION_STOP_ADHAN"
        const val ACTION_PRAYER_DONE = "com.atharlayanqati.athr.ACTION_PRAYER_DONE"
        const val ACTION_PRAYER_SNOOZE = "com.atharlayanqati.athr.ACTION_PRAYER_SNOOZE"
        private const val SNOOZE_ID_OFFSET = 42000
    }
}
