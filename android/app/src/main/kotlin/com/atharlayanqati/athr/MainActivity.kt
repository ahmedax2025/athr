package com.atharlayanqati.athr

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Address
import android.location.Geocoder
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : AudioServiceActivity() {
    private val channelName = "com.atharlayanqati.athr/platform"
    private val compassChannelName = "com.atharlayanqati.athr/compass"
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingBatteryResult: MethodChannel.Result? = null
    private val notifReqCode = 4021
    private val batteryReqCode = 4022

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AthrNotificationHelper.ensureChannels(this)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, compassChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var sensorManager: SensorManager? = null
                private var listener: SensorEventListener? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
                    sensorManager = sm
                    val rotSensor = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                    val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
                    val rMat = FloatArray(9)
                    val orient = FloatArray(3)
                    var gravity: FloatArray? = null
                    var geomagnetic: FloatArray? = null

                    val l = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            var deg: Double? = null
                            if (event.sensor.type == Sensor.TYPE_ROTATION_VECTOR) {
                                SensorManager.getRotationMatrixFromVector(rMat, event.values)
                                SensorManager.getOrientation(rMat, orient)
                                deg = (Math.toDegrees(orient[0].toDouble()) + 360.0) % 360.0
                            } else {
                                if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
                                    gravity = event.values.clone()
                                } else if (event.sensor.type == Sensor.TYPE_MAGNETIC_FIELD) {
                                    geomagnetic = event.values.clone()
                                }
                                val g = gravity
                                val m = geomagnetic
                                if (g != null && m != null && SensorManager.getRotationMatrix(rMat, null, g, m)) {
                                    SensorManager.getOrientation(rMat, orient)
                                    deg = (Math.toDegrees(orient[0].toDouble()) + 360.0) % 360.0
                                }
                            }
                            if (deg != null && !deg.isNaN()) {
                                events?.success(deg)
                            }
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    listener = l
                    if (rotSensor != null) {
                        sm.registerListener(l, rotSensor, SensorManager.SENSOR_DELAY_UI)
                    } else if (accel != null && mag != null) {
                        sm.registerListener(l, accel, SensorManager.SENSOR_DELAY_UI)
                        sm.registerListener(l, mag, SensorManager.SENSOR_DELAY_UI)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { sensorManager?.unregisterListener(it) }
                    listener = null
                    sensorManager = null
                }
            })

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
                    "consumePendingPostAdhanPrayer" -> {
                        val pending = intent?.getStringExtra("postAdhanPrayer")
                        if (!pending.isNullOrBlank()) {
                            intent?.removeExtra("postAdhanPrayer")
                        }
                        result.success(pending)
                    }
                    "hasDndPolicyAccess" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            nm.isNotificationPolicyAccessGranted
                        } else {
                            true
                        }
                        result.success(granted)
                    }
                    "openDndPolicySettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            startActivitySafely(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        }
                        result.success(null)
                    }
                    "openBatteryOptimizationSettings" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        if (pm.isIgnoringBatteryOptimizations(packageName)) {
                            result.success(true)
                        } else {
                            val pkgUri = Uri.parse("package:$packageName")
                            val reqIntent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = pkgUri
                            }
                            try {
                                pendingBatteryResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(reqIntent, batteryReqCode)
                            } catch (_: Exception) {
                                pendingBatteryResult = null
                                startActivitySafely(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                result.success(pm.isIgnoringBatteryOptimizations(packageName))
                            }
                        }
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
                    "scheduleTestAdhanIn10s" -> {
                        val audioPath = call.argument<String>("audioPath")
                        val muezzinId = call.argument<String>("muezzinId")
                        val playMode = call.argument<String>("playMode") ?: "full"
                        val ok = AthrNotificationHelper.scheduleTestAdhanIn10s(this, audioPath, muezzinId, playMode)
                        result.success(ok)
                    }
                    "previewAdhanAudio" -> {
                        val audioPath = call.argument<String>("audioPath")
                        val muezzinId = call.argument<String>("muezzinId")
                        val playMode = call.argument<String>("playMode") ?: "full"
                        val resolved = AthrNotificationHelper.resolveLocalAudioPath(this, audioPath, muezzinId)
                        AthrAdhanService.start(
                            context = this,
                            notifId = 99811,
                            title = "معاينة صوت الأذان — أثر لا ينقطع",
                            body = "جاري تشغيل صوت الأذان المختار",
                            audioPath = resolved,
                            playMode = playMode,
                            isPreview = true
                        )
                        result.success(true)
                    }
                    "stopAdhanPlayback" -> {
                        AthrAdhanService.stop(this)
                        NotificationManagerCompat.from(this).cancel(99810)
                        NotificationManagerCompat.from(this).cancel(99811)
                        result.success(null)
                    }
                    "sendTestNotification" -> {
                        val title = call.argument<String>("title") ?: "أثر لا ينقطع"
                        val body = call.argument<String>("body") ?: ""
                        val channelId = call.argument<String>("channelId") ?: AthrNotificationHelper.CHANNEL_GENERAL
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
                    "sendTestFollowupNotification" -> {
                        val prayerName = call.argument<String>("prayerName") ?: "الظهر"
                        val dk = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US)
                            .format(java.util.Date())
                        AthrNotificationHelper.ensureChannels(this)
                        AthrNotificationHelper.showPrayerFollowupNotification(
                            context = this,
                            id = 99812,
                            title = "متابعة صلاة $prayerName",
                            body = "هل صليت $prayerName ولا لسة؟",
                            prayerName = prayerName,
                            dayKey = dk,
                            nextPrayerMillis = -1L,
                            snoozeCount = 0,
                            playSound = true
                        )
                        result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                    }
                    "consumePostAdhanDua" -> {
                        val p = intent?.getStringExtra("postAdhanPrayer")
                        if (!p.isNullOrBlank()) {
                            intent?.removeExtra("postAdhanPrayer")
                        }
                        result.success(p)
                    }
                    "isUnmeteredNetwork" -> {
                        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                        result.success(!cm.isActiveNetworkMetered)
                    }
                    "reverseGeocodeCity" -> {
                        val lat = call.argument<Double>("lat")
                        val lng = call.argument<Double>("lng")
                        if (lat == null || lng == null) {
                            result.success(null)
                        } else {
                            reverseGeocode(lat, lng, result)
                        }
                    }
                    "scheduleBackgroundAudioSync" -> {
                        @Suppress("UNCHECKED_CAST")
                        val tasks = call.argument<List<Map<String, Any>>>("tasks") ?: emptyList()
                        val wifiOnly = call.argument<Boolean>("wifiOnly") ?: false
                        if (tasks.isNotEmpty()) {
                            AthrAudioSyncWorker.enqueue(this, tasks, wifiOnly)
                        }
                        result.success(null)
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
                    "updatePrayerWidget" -> {
                        val nextName = call.argument<String>("nextName") ?: "الصلاة القادمة"
                        val nextTime = call.argument<String>("nextTime") ?: "--:--"
                        val city = call.argument<String>("city") ?: "القاهرة"
                        val hijriDate = call.argument<String>("hijriDate") ?: "أثر لا ينقطع"
                        AthrPrayerWidgetProvider.saveAndRefresh(
                            this, nextName, nextTime, city, hijriDate
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun reverseGeocode(lat: Double, lng: Double, result: MethodChannel.Result) {
        val mainHandler = Handler(Looper.getMainLooper())
        if (!Geocoder.isPresent()) {
            result.success(null)
            return
        }
        val geocoder = Geocoder(this, Locale("ar"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                geocoder.getFromLocation(lat, lng, 1) { list ->
                    val name = formatAddressCity(list.firstOrNull())
                    mainHandler.post { result.success(name) }
                }
            } catch (_: Exception) {
                result.success(null)
            }
        } else {
            Thread {
                val name = try {
                    @Suppress("DEPRECATION")
                    val list = geocoder.getFromLocation(lat, lng, 1)
                    formatAddressCity(list?.firstOrNull())
                } catch (_: Exception) {
                    null
                }
                mainHandler.post { result.success(name) }
            }.start()
        }
    }

    private fun formatAddressCity(addr: Address?): String? {
        if (addr == null) return null
        val city = addr.locality
            ?: addr.subAdminArea
            ?: addr.adminArea
        val country = addr.countryName
        return when {
            !city.isNullOrBlank() && !country.isNullOrBlank() -> "$city، $country"
            !city.isNullOrBlank() -> city
            !country.isNullOrBlank() -> country
            else -> null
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == batteryReqCode) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pendingBatteryResult?.success(pm.isIgnoringBatteryOptimizations(packageName))
            pendingBatteryResult = null
        }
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
                val resolved = AthrNotificationHelper.resolveLocalAudioPath(this, null)
                if (resolved != null) {
                    AthrAdhanService.start(
                        context = this,
                        notifId = 99811,
                        title = "معاينة صوت الأذان — أثر لا ينقطع",
                        body = "جاري تشغيل صوت الأذان المختار",
                        audioPath = resolved,
                        playMode = "short",
                        isPreview = true
                    )
                } else {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    RingtoneManager.getRingtone(this, uri)?.play()
                }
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
