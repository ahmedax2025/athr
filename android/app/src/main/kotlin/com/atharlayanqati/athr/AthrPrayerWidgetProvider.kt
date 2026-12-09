package com.atharlayanqati.athr

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

class AthrPrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private const val PREFS_NAME = "athr_widget_prefs"
        private const val LOCKSCREEN_CHANNEL_ID = "athr_lockscreen_prayer"
        private const val LOCKSCREEN_NOTIF_ID = 44201

        fun saveAndRefresh(
            context: Context,
            nextName: String,
            nextTime: String,
            city: String,
            hijriDate: String
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString("next_name", nextName)
                .putString("next_time", nextTime)
                .putString("city", city)
                .putString("hijri_date", hijriDate)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, AthrPrayerWidgetProvider::class.java)
            )
            for (id in ids) {
                updateWidget(context, manager, id)
            }

            updateLockScreenBanner(context, nextName, nextTime, city, hijriDate)
        }

        private fun updateLockScreenBanner(
            context: Context,
            nextName: String,
            nextTime: String,
            city: String,
            hijriDate: String
        ) {
            try {
                if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val ch = NotificationChannel(
                        LOCKSCREEN_CHANNEL_ID,
                        "مواقيت الصلاة على شاشة القفل",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        setShowBadge(false)
                        setSound(null, null)
                        enableVibration(false)
                        lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                    }
                    nm.createNotificationChannel(ch)
                }

                val launchIntent = Intent(context, MainActivity::class.java)
                val pi = PendingIntent.getActivity(
                    context,
                    44201,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val views = RemoteViews(context.packageName, R.layout.athr_lockscreen_prayer).apply {
                    setTextViewText(R.id.lock_eyebrow, "الصلاة القادمة · $city")
                    setTextViewText(R.id.lock_next_name, nextName)
                    setTextViewText(R.id.lock_next_time, nextTime)
                    setTextViewText(R.id.lock_subtitle, hijriDate)
                    AthrNotificationHelper.buildLargeAppIcon(context)?.let {
                        setImageViewBitmap(R.id.lock_app_icon, it)
                    }
                }

                val notif = NotificationCompat.Builder(context, LOCKSCREEN_CHANNEL_ID)
                    .setSmallIcon(R.drawable.ic_stat_athr)
                    .setColor(0xFF13383F.toInt())
                    .setCustomContentView(views)
                    .setCustomBigContentView(views)
                    .setContentTitle("الصلاة القادمة: $nextName ($nextTime)")
                    .setContentText("$city  ·  $hijriDate")
                    .setOngoing(true)
                    .setSilent(true)
                    .setOnlyAlertOnce(true)
                    .setCategory(NotificationCompat.CATEGORY_STATUS)
                    .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                    .setPriority(NotificationCompat.PRIORITY_LOW)
                    .setContentIntent(pi)
                    .build()

                nm.notify(LOCKSCREEN_NOTIF_ID, notif)
            } catch (_: Exception) {
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val nextName = prefs.getString("next_name", "الصلاة القادمة") ?: "الصلاة القادمة"
            val nextTime = prefs.getString("next_time", "--:--") ?: "--:--"
            val city = prefs.getString("city", "القاهرة") ?: "القاهرة"
            val hijriDate = prefs.getString("hijri_date", "أثر لا ينقطع") ?: "أثر لا ينقطع"

            val views = RemoteViews(context.packageName, R.layout.athr_prayer_widget)
            views.setTextViewText(R.id.widget_next_name, nextName)
            views.setTextViewText(R.id.widget_next_time, nextTime)
            views.setTextViewText(R.id.widget_city, city)
            views.setTextViewText(R.id.widget_hijri, hijriDate)

            val launchIntent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            manager.updateAppWidget(widgetId, views)
        }
    }
}
