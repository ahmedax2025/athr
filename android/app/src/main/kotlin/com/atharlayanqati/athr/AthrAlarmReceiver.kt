package com.atharlayanqati.athr

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AthrAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 100)
        val title = intent.getStringExtra("title") ?: "أثر لا ينقطع"
        val body = intent.getStringExtra("body") ?: ""
        val channelId = intent.getStringExtra("channelId") ?: "athr_general"
        val playSound = intent.getBooleanExtra("playSound", false)
        AthrNotificationHelper.showNotification(context, id, title, body, channelId, playSound)
    }
}
