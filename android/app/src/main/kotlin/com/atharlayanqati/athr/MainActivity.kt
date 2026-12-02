package com.atharlayanqati.athr

import android.Manifest
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.atharlayanqati.athr/platform"
    private var pendingPermResult: MethodChannel.Result? = null
    private val notifReqCode = 4021

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AthrNotificationHelper.ensureChannels(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDiagnostics" -> result.success(collectDiagnostics())
                    "requestNotificationPermission" -> requestNotifPermission(result)
                    "openNotificationSettings" -> {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        }
                        startActivitySafely(intent)
                        result.success(null)
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivitySafely(intent)
                        }
                        result.success(null)
                    }
                    "openBatteryOptimizationSettings" -> {
                        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        startActivitySafely(intent)
                        result.success(null)
                    }
                    "scheduleAlarms" -> {
                        @Suppress("UNCHECKED_CAST")
                        val alarms = call.argument<List<Map<String, Any>>>("alarms") ?: emptyList()
                        val count = AthrNotificationHelper.scheduleAlarms(this, alarms)
                        result.success(count)
                    }
                    "cancelAllAlarms" -> {
                        AthrNotificationHelper.cancelAllAlarms(this)
                        result.success(null)
                    }
                    "sendTestNotification" -> {
                        val title = call.argument<String>("title") ?: "أثر لا ينقطع"
                        val body = call.argument<String>("body") ?: ""
                        val channelId = call.argument<String>("channelId") ?: "athr_general"
                        AthrNotificationHelper.showNotification(
                            this,
                            9999,
                            title,
                            body,
                            channelId,
                            true
                        )
                        result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                    }
                    "playFeedbackTone" -> {
                        val kind = call.argument<String>("kind") ?: "click"
                        playTone(kind)
                        result.success(null)
                    }
                    "setReaderBrightness" -> {
                        val value = call.argument<Double>("brightness")
                        val lp = window.attributes
                        lp.screenBrightness = value?.toFloat()?.coerceIn(0.05f, 1.0f) ?: -1.0f
                        window.attributes = lp
                        result.success(null)
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val subject = call.argument<String>("subject")
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                            if (subject != null) putExtra(Intent.EXTRA_SUBJECT, subject)
                        }
                        startActivity(Intent.createChooser(intent, "مشاركة"))
                        result.success(true)
                    }
                    "sharePngBytes" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "athr_card.png"
                        val text = call.argument<String>("text")
                        if (bytes == null) {
                            result.success(false)
                        } else {
                            result.success(sharePngFile(bytes, fileName, text))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun collectDiagnostics(): Map<String, Any> {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val exactAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
        val notifGranted = NotificationManagerCompat.from(this).areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED)

        return mapOf(
            "sdkInt" to Build.VERSION.SDK_INT,
            "notificationsEnabled" to notifGranted,
            "exactAlarmAllowed" to exactAllowed,
            "ignoringBatteryOptimizations" to powerManager.isIgnoringBatteryOptimizations(packageName),
            "scheduledCount" to AthrNotificationHelper.getScheduledCount(this)
        )
    }

    private fun requestNotifPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
            return
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingPermResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notifReqCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notifReqCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    private fun playTone(kind: String) {
        try {
            if (kind == "adhan_preview") {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                RingtoneManager.getRingtone(this, uri)?.play()
            } else {
                val tg = ToneGenerator(AudioManager.STREAM_SYSTEM, 35)
                tg.startTone(ToneGenerator.TONE_PROP_BEEP, 28)
            }
        } catch (_: Exception) {
        }
    }

    private fun sharePngFile(bytes: ByteArray, fileName: String, text: String?): Boolean {
        return try {
            val outFile = File(cacheDir, fileName)
            outFile.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", outFile)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (!text.isNullOrBlank()) putExtra(Intent.EXTRA_TEXT, text)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, "مشاركة البطاقة"))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun startActivitySafely(intent: Intent) {
        try {
            startActivity(intent)
        } catch (_: Exception) {
        }
    }
}
