package com.atharlayanqati.athr

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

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
