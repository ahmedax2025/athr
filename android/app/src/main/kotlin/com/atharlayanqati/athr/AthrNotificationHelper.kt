package com.atharlayanqati.athr

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject

object AthrNotificationHelper {
    private const val PREFS_NAME = "athr_alarms_store"
    private const val KEY_ALARMS = "scheduled_alarms"

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channels = listOf(
            NotificationChannel(
                "athr_prayer_adhan",
                "الأذان ومواقيت الصلاة",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "تنبيهات دخول وقت الصلاة والأذان"
                enableVibration(true)
            },
            NotificationChannel(
                "athr_prayer_pre_post",
                "تذكيرات الصلاة وقيام الليل",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "تنبيهات ما قبل الصلاة وبعدها وقيام الليل"
            },
            NotificationChannel(
                "athr_wird_hisn",
                "الورد اليومي وحصن المسلم",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "تذكير الورد القرآني وأذكار الصباح والمساء"
            },
            NotificationChannel(
                "athr_general",
                "تنبيهات أثر لا ينقطع",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "التنبيهات العامة واختبارات الإشعارات"
            }
        )
        channels.forEach { manager.createNotificationChannel(it) }
    }

    fun showNotification(
        context: Context,
        id: Int,
        title: String,
        body: String,
        channelId: String,
        playSound: Boolean
    ) {
        ensureChannels(context)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            id,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_athr)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setPriority(
                if (channelId == "athr_prayer_adhan") {
                    NotificationCompat.PRIORITY_HIGH
                } else {
                    NotificationCompat.PRIORITY_DEFAULT
                }
            )

        if (playSound) {
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
            // Notification permission was revoked at runtime.
        }
    }

    fun scheduleAlarms(context: Context, alarms: List<Map<String, Any>>): Int {
        ensureChannels(context)
        cancelAllAlarms(context)
        val now = System.currentTimeMillis()
        val array = JSONArray()
        var scheduled = 0
        for (item in alarms) {
            val id = (item["id"] as? Number)?.toInt() ?: continue
            val triggerAt = (item["triggerAtMillis"] as? Number)?.toLong() ?: continue
            if (triggerAt <= now) continue
            val title = item["title"] as? String ?: "أثر لا ينقطع"
            val body = item["body"] as? String ?: ""
            val channelId = item["channelId"] as? String ?: "athr_general"
            val playSound = item["playSound"] as? Boolean ?: false

            registerSingleAlarm(context, id, triggerAt, title, body, channelId, playSound)
            array.put(
                JSONObject().apply {
                    put("id", id)
                    put("triggerAtMillis", triggerAt)
                    put("title", title)
                    put("body", body)
                    put("channelId", channelId)
                    put("playSound", playSound)
                }
            )
            scheduled++
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS, array.toString())
            .apply()
        return scheduled
    }

    fun rescheduleStoredAlarms(context: Context) {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, null) ?: return
        val now = System.currentTimeMillis()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                val triggerAt = obj.getLong("triggerAtMillis")
                if (triggerAt <= now) continue
                registerSingleAlarm(
                    context = context,
                    id = obj.getInt("id"),
                    triggerAtMillis = triggerAt,
                    title = obj.getString("title"),
                    body = obj.getString("body"),
                    channelId = obj.getString("channelId"),
                    playSound = obj.optBoolean("playSound", false)
                )
            }
        } catch (_: Exception) {
        }
    }

    fun getScheduledCount(context: Context): Int {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, null) ?: return 0
        val now = System.currentTimeMillis()
        var count = 0
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                if (array.getJSONObject(i).getLong("triggerAtMillis") > now) {
                    count++
                }
            }
        } catch (_: Exception) {
        }
        return count
    }

    fun cancelAllAlarms(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, null)
        if (raw != null) {
            try {
                val array = JSONArray(raw)
                for (i in 0 until array.length()) {
                    val id = array.getJSONObject(i).getInt("id")
                    val pi = PendingIntent.getBroadcast(
                        context,
                        id,
                        Intent(context, AthrAlarmReceiver::class.java),
                        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                    )
                    if (pi != null) {
                        alarmManager.cancel(pi)
                        pi.cancel()
                    }
                }
            } catch (_: Exception) {
            }
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_ALARMS)
            .apply()
    }

    private fun registerSingleAlarm(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
        channelId: String,
        playSound: Boolean
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AthrAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
            putExtra("channelId", channelId)
            putExtra("playSound", playSound)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }

        try {
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }
}
