package com.atharlayanqati.athr

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object AthrNotificationHelper {
    private const val PREFS_NAME = "athr_alarms_store"
    private const val KEY_ALARMS = "scheduled_alarms"
    private const val KEY_SNOOZE_IDS = "scheduled_snooze_ids"
    const val CHANNEL_ADHAN = "athr_prayer_adhan"
    const val CHANNEL_ADHAN_PLAYBACK = "athr_prayer_adhan"
    const val CHANNEL_PRE_PRAYER = "athr_prayer_pre_alert"
    const val CHANNEL_PRE_POST = "athr_prayer_pre_alert"
    const val CHANNEL_WIRD_HISN = "athr_wird_hisn"
    const val CHANNEL_GENERAL = "athr_general"

    fun normalizeChannelId(channelId: String): String = when (channelId) {
        "athr_prayer_pre_post" -> CHANNEL_PRE_PRAYER
        "athr_adhan_playback" -> CHANNEL_ADHAN
        else -> channelId
    }

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        // Remove legacy redundant channels
        runCatching { manager.deleteNotificationChannel("athr_adhan_playback") }
        runCatching { manager.deleteNotificationChannel("athr_prayer_pre_post") }
        runCatching { manager.deleteNotificationChannel("fcm_fallback_notification_channel") }
        val defaultSoundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val soundAttrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channels = listOf(
            NotificationChannel(
                CHANNEL_ADHAN,
                "الأذان ومواقيت الصلاة",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "تنبيهات الأذان ودخول وقت الصلاة وقيام الليل"
                enableVibration(true)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
            NotificationChannel(
                CHANNEL_PRE_PRAYER,
                "تنبيه اقتراب الصلاة ومتابعتها",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "إشعار صوتي قبل دخول وقت الصلاة ومتابعة الصلاة بعدها"
                enableVibration(true)
                setSound(defaultSoundUri, soundAttrs)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            },
            NotificationChannel(
                CHANNEL_WIRD_HISN,
                "التذكيرات والأذكار",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "الورد اليومي والأذكار وسورة الكهف"
                enableVibration(true)
                setSound(defaultSoundUri, soundAttrs)
            },
            NotificationChannel(
                CHANNEL_GENERAL,
                "الإشعارات العامة",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "التنبيهات العامة وإشعارات الختمات"
                enableVibration(true)
                setSound(defaultSoundUri, soundAttrs)
            }
        )
        channels.forEach { manager.createNotificationChannel(it) }
    }

    fun buildLargeAppIcon(context: Context): Bitmap? = runCatching {
        val drawable = context.packageManager.getApplicationIcon(context.packageName)
        val bmp = Bitmap.createBitmap(128, 128, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        bmp
    }.getOrElse {
        runCatching {
            BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)
        }.getOrNull()
    }

    private fun buildVipRemoteViews(
        context: Context,
        title: String,
        body: String
    ): RemoteViews = RemoteViews(context.packageName, R.layout.athr_vip_notification).apply {
        setTextViewText(R.id.vip_notif_title, title)
        setTextViewText(R.id.vip_notif_body, body)
        buildLargeAppIcon(context)?.let { setImageViewBitmap(R.id.vip_notif_icon, it) }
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
        val safeChannelId = normalizeChannelId(channelId)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (safeChannelId == CHANNEL_ADHAN && title.contains("أذان")) {
                putExtra("postAdhanPrayer", title)
            }
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            id,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val largeIcon = buildLargeAppIcon(context)
        val vipViews = buildVipRemoteViews(context, title, body)

        val builder = NotificationCompat.Builder(context, safeChannelId)
            .setSmallIcon(R.drawable.ic_stat_athr)
            .setColor(0xFF13383F.toInt())
            .apply { if (largeIcon != null) setLargeIcon(largeIcon) }
            .setCustomContentView(vipViews)
            .setCustomBigContentView(vipViews)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setPriority(NotificationCompat.PRIORITY_HIGH)

        if (playSound) {
            builder.setDefaults(NotificationCompat.DEFAULT_ALL)
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
        } else {
            builder.setSilent(true)
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
            // Notification permission was revoked at runtime.
        }
    }

    fun isPrayerAlreadyDone(context: Context, prayerName: String?, dayKey: String?): Boolean {
        if (prayerName.isNullOrBlank()) return false
        val dk = if (dayKey.isNullOrBlank()) {
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        } else {
            dayKey
        }
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return prefs.getBoolean("flutter.prayer_${dk}_$prayerName", false)
    }

    fun resolveLocalAudioPath(context: Context, intentPath: String?, muezzinId: String? = null): String? {
        if (!intentPath.isNullOrBlank()) {
            if (intentPath.startsWith("raw://")) return intentPath
            val f = File(intentPath)
            if (f.exists() && f.length() > 4096L) return f.absolutePath
        }
        if (muezzinId == "system" || muezzinId == "builtin_system") {
            return null
        }
        return try {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val raw = prefs.getString("flutter.adhan_local_paths_v1", null) ?: return null
            val obj = JSONObject(raw)
            val preferred = muezzinId?.takeIf { it.isNotBlank() }?.let { obj.optString(it) }
            if (!preferred.isNullOrBlank() && File(preferred).let { it.exists() && it.length() > 4096L }) {
                return preferred
            }
            if (!muezzinId.isNullOrBlank()) {
                return null
            }
            val keys = obj.keys()
            while (keys.hasNext()) {
                val p = obj.optString(keys.next())
                if (p.isNotBlank() && File(p).let { it.exists() && it.length() > 4096L }) {
                    return p
                }
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    fun showPrayerFollowupNotification(
        context: Context,
        id: Int,
        title: String,
        body: String,
        prayerName: String,
        dayKey: String,
        nextPrayerMillis: Long,
        snoozeCount: Int,
        playSound: Boolean
    ) {
        if (isPrayerAlreadyDone(context, prayerName, dayKey)) return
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

        val doneIntent = Intent(context, AthrActionReceiver::class.java).apply {
            action = AthrActionReceiver.ACTION_PRAYER_DONE
            putExtra("notifId", id)
            putExtra("prayerName", prayerName)
            putExtra("dayKey", dayKey)
        }
        val donePi = PendingIntent.getBroadcast(
            context,
            id + 51000,
            doneIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(context, AthrActionReceiver::class.java).apply {
            action = AthrActionReceiver.ACTION_PRAYER_SNOOZE
            putExtra("notifId", id)
            putExtra("prayerName", prayerName)
            putExtra("dayKey", dayKey)
            putExtra("nextPrayerMillis", nextPrayerMillis)
            putExtra("snoozeCount", snoozeCount)
        }
        val snoozePi = PendingIntent.getBroadcast(
            context,
            id + 61000,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val largeIcon = buildLargeAppIcon(context)
        val vipBody = "هل أتممت صلاة $prayerName الآن؟ سجّل صلاتك بلمسة واحدة في سجل صلواتك."
        val vipViews = buildVipRemoteViews(context, "موعد صلاة $prayerName — طمئن قلبك", vipBody)
        val builder = NotificationCompat.Builder(context, CHANNEL_PRE_POST)
            .setSmallIcon(R.drawable.ic_stat_athr)
            .setColor(0xFF0E4D57.toInt())
            .apply { if (largeIcon != null) setLargeIcon(largeIcon) }
            .setCustomContentView(vipViews)
            .setCustomBigContentView(vipViews)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setContentTitle("موعد صلاة $prayerName — طمئن قلبك")
            .setContentText(vipBody)
            .setStyle(
                NotificationCompat.BigTextStyle().bigText(
                    "هل أتممت صلاة $prayerName الآن؟\nاختر «أتممت الصلاة ✓» لتسجيلها دون فتح التطبيق، أو «ذكّرني بعد 15 د» للتذكير اللطيف."
                )
            )
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .addAction(0, "أتممت الصلاة ✓", donePi)

        val canSnooze = snoozeCount < 3 &&
            (nextPrayerMillis <= 0L || (System.currentTimeMillis() + 15L * 60L * 1000L) < (nextPrayerMillis - 60_000L))
        if (canSnooze) {
            builder.addAction(0, "ذكّرني بعد 15 د", snoozePi)
        }

        if (playSound) {
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
        }
    }

    fun scheduleFollowupSnooze(
        context: Context,
        alarmId: Int,
        triggerAtMillis: Long,
        prayerName: String,
        dayKey: String,
        nextPrayerMillis: Long,
        snoozeCount: Int
    ) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val snoozeIds = (prefs.getStringSet(KEY_SNOOZE_IDS, emptySet()) ?: emptySet()).toMutableSet()
        snoozeIds.add(alarmId.toString())
        prefs.edit().putStringSet(KEY_SNOOZE_IDS, snoozeIds).apply()
        registerSingleAlarm(
            context = context,
            id = alarmId,
            triggerAtMillis = triggerAtMillis,
            title = "تذكير لطيف بصلاة $prayerName",
            body = "تقبّل الله طاعتك — هل صليت $prayerName؟",
            channelId = CHANNEL_PRE_POST,
            playSound = true,
            kind = "followup",
            prayerName = prayerName,
            audioPath = null,
            muezzinId = null,
            playMode = "full",
            dayKey = dayKey,
            nextPrayerMillis = nextPrayerMillis,
            snoozeCount = snoozeCount,
            isTest = false
        )
    }

    fun scheduleTestAdhanIn10s(
        context: Context,
        audioPath: String?,
        muezzinId: String? = null,
        playMode: String
    ): Boolean {
        ensureChannels(context)
        val triggerAt = System.currentTimeMillis() + 10_000L
        val resolved = resolveLocalAudioPath(context, audioPath, muezzinId)
        registerSingleAlarm(
            context = context,
            id = 99810,
            triggerAtMillis = triggerAt,
            title = "اختبار الأذان — أثر لا ينقطع",
            body = "تجربة صوت الأذان في الخلفية — يمكنك الإيقاف في أي وقت",
            channelId = CHANNEL_ADHAN,
            playSound = true,
            kind = "adhan",
            prayerName = "اختبار",
            audioPath = resolved,
            muezzinId = muezzinId,
            playMode = playMode,
            dayKey = null,
            nextPrayerMillis = -1L,
            snoozeCount = 0,
            isTest = true
        )
        return true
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
            val channelId = item["channelId"] as? String ?: CHANNEL_GENERAL
            val playSound = item["playSound"] as? Boolean ?: false
            val kind = item["kind"] as? String ?: "general"
            val prayerName = item["prayerName"] as? String
            val audioPath = item["audioPath"] as? String
            val muezzinId = item["muezzinId"] as? String
            val playMode = item["playMode"] as? String ?: "full"
            val dayKey = item["dayKey"] as? String
            val nextPrayerMillis = (item["nextPrayerMillis"] as? Number)?.toLong() ?: -1L

            registerSingleAlarm(
                context = context,
                id = id,
                triggerAtMillis = triggerAt,
                title = title,
                body = body,
                channelId = channelId,
                playSound = playSound,
                kind = kind,
                prayerName = prayerName,
                audioPath = audioPath,
                muezzinId = muezzinId,
                playMode = playMode,
                dayKey = dayKey,
                nextPrayerMillis = nextPrayerMillis,
                snoozeCount = 0,
                isTest = false
            )
            array.put(
                JSONObject().apply {
                    put("id", id)
                    put("triggerAtMillis", triggerAt)
                    put("title", title)
                    put("body", body)
                    put("channelId", channelId)
                    put("playSound", playSound)
                    put("kind", kind)
                    if (prayerName != null) put("prayerName", prayerName)
                    if (audioPath != null) put("audioPath", audioPath)
                    if (muezzinId != null) put("muezzinId", muezzinId)
                    put("playMode", playMode)
                    if (dayKey != null) put("dayKey", dayKey)
                    if (nextPrayerMillis > 0L) put("nextPrayerMillis", nextPrayerMillis)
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
                    playSound = obj.optBoolean("playSound", false),
                    kind = obj.optString("kind", "general"),
                    prayerName = obj.optString("prayerName", "").takeIf { it.isNotEmpty() },
                    audioPath = obj.optString("audioPath", "").takeIf { it.isNotEmpty() },
                    muezzinId = obj.optString("muezzinId", "").takeIf { it.isNotEmpty() },
                    playMode = obj.optString("playMode", "full"),
                    dayKey = obj.optString("dayKey", "").takeIf { it.isNotEmpty() },
                    nextPrayerMillis = obj.optLong("nextPrayerMillis", -1L),
                    snoozeCount = 0,
                    isTest = false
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
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_ALARMS, null)
        if (raw != null) {
            try {
                val array = JSONArray(raw)
                for (i in 0 until array.length()) {
                    val id = array.getJSONObject(i).getInt("id")
                    cancelAlarmId(context, alarmManager, id)
                }
            } catch (_: Exception) {
            }
        }
        val snoozeIds = prefs.getStringSet(KEY_SNOOZE_IDS, emptySet()) ?: emptySet()
        for (rawId in snoozeIds) {
            rawId.toIntOrNull()?.let { cancelAlarmId(context, alarmManager, it) }
        }
        prefs.edit()
            .remove(KEY_ALARMS)
            .remove(KEY_SNOOZE_IDS)
            .apply()
    }

    private fun cancelAlarmId(context: Context, alarmManager: AlarmManager, id: Int) {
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

    private fun registerSingleAlarm(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
        channelId: String,
        playSound: Boolean,
        kind: String,
        prayerName: String?,
        audioPath: String?,
        muezzinId: String?,
        playMode: String,
        dayKey: String?,
        nextPrayerMillis: Long,
        snoozeCount: Int,
        isTest: Boolean
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AthrAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("triggerAtMillis", triggerAtMillis)
            putExtra("title", title)
            putExtra("body", body)
            putExtra("channelId", channelId)
            putExtra("playSound", playSound)
            putExtra("kind", kind)
            if (prayerName != null) putExtra("prayerName", prayerName)
            if (audioPath != null) putExtra("audioPath", audioPath)
            if (muezzinId != null) putExtra("muezzinId", muezzinId)
            putExtra("playMode", playMode)
            if (dayKey != null) putExtra("dayKey", dayKey)
            putExtra("nextPrayerMillis", nextPrayerMillis)
            putExtra("snoozeCount", snoozeCount)
            putExtra("isTest", isTest)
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
            if ((kind == "adhan" || kind == "fajr_verse" || kind == "pre_prayer") &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP
            ) {
                // setAlarmClock completely bypasses Doze mode on Android & OEM battery killers
                val showIntent = PendingIntent.getActivity(
                    context,
                    id + 81000,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent)
                alarmManager.setAlarmClock(info, pi)
            } else if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }
}
