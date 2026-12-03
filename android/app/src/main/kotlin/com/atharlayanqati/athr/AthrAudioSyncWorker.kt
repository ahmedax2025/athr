package com.atharlayanqati.athr

import android.content.Context
import android.net.ConnectivityManager
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

class AthrAudioSyncWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_TASKS, null) ?: return@withContext Result.success()
        val wifiOnly = prefs.getBoolean(KEY_WIFI_ONLY, false)

        if (wifiOnly && isMeteredConnection()) {
            return@withContext Result.retry()
        }

        val tasks = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return@withContext Result.failure()
        }

        val flutterPrefs =
            applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val existingMapRaw = flutterPrefs.getString("flutter.adhan_local_paths_v1", "{}") ?: "{}"
        val localMap = try {
            JSONObject(existingMapRaw)
        } catch (_: Exception) {
            JSONObject()
        }

        var hadRetryableError = false
        for (i in 0 until tasks.length()) {
            val item = tasks.optJSONObject(i) ?: continue
            val id = item.optString("id")
            val urlStr = item.optString("url")
            val fallbackUrl = item.optString("sourceUrl")
            val targetPath = item.optString("targetPath")
            val expectedSha = item.optString("sha256").trim().lowercase()
            if (targetPath.isBlank() || urlStr.isBlank()) continue

            val target = File(targetPath)
            target.parentFile?.mkdirs()

            if (target.exists() && target.length() > 8192L) {
                if (expectedSha.isEmpty() || sha256Of(target) == expectedSha) {
                    if (id.isNotBlank()) localMap.put(id, target.absolutePath)
                    continue
                }
            }

            val urls = listOf(urlStr, fallbackUrl).filter { it.startsWith("https://") }.distinct()
            var succeeded = false
            for (url in urls) {
                if (downloadVerified(url, target, expectedSha)) {
                    if (id.isNotBlank()) localMap.put(id, target.absolutePath)
                    succeeded = true
                    break
                }
            }
            if (!succeeded) hadRetryableError = true
        }

        flutterPrefs.edit().putString("flutter.adhan_local_paths_v1", localMap.toString()).apply()
        if (hadRetryableError) Result.retry() else Result.success()
    }

    private fun isMeteredConnection(): Boolean {
        val cm = applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        return cm.isActiveNetworkMetered
    }

    private fun downloadVerified(urlStr: String, target: File, expectedSha: String): Boolean {
        val tmp = File("${target.absolutePath}.tmp")
        var conn: HttpURLConnection? = null
        return try {
            val existingBytes = if (tmp.exists() && tmp.length() > 0L) tmp.length() else 0L
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                connectTimeout = 20_000
                readTimeout = 40_000
                if (existingBytes > 0L) {
                    setRequestProperty("Range", "bytes=$existingBytes-")
                }
            }
            val code = conn.responseCode
            if (code !in 200..299 && code != 206) {
                return false
            }
            val append = code == 206 && existingBytes > 0L
            conn.inputStream.use { input ->
                FileOutputStream(tmp, append).use { output ->
                    val buffer = ByteArray(16 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                    }
                }
            }
            if (!tmp.exists() || tmp.length() < 8192L) {
                tmp.delete()
                return false
            }
            if (expectedSha.isNotEmpty() && sha256Of(tmp) != expectedSha) {
                tmp.delete()
                return false
            }
            if (target.exists()) target.delete()
            tmp.renameTo(target)
        } catch (_: Exception) {
            false
        } finally {
            conn?.disconnect()
        }
    }

    private fun sha256Of(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(16 * 1024)
            while (true) {
                val r = input.read(buf)
                if (r <= 0) break
                md.update(buf, 0, r)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }

    companion object {
        private const val PREFS_NAME = "athr_audio_sync_prefs"
        private const val KEY_TASKS = "tasks_json"
        private const val KEY_WIFI_ONLY = "wifi_only"
        private const val UNIQUE_WORK_NAME = "athr_audio_sync_work"

        fun enqueue(context: Context, tasks: List<Map<String, Any>>, wifiOnly: Boolean) {
            val array = JSONArray()
            for (t in tasks) {
                val obj = JSONObject()
                t.forEach { (k, v) -> obj.put(k, v) }
                array.put(obj)
            }
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_TASKS, array.toString())
                .putBoolean(KEY_WIFI_ONLY, wifiOnly)
                .apply()

            val constraints = Constraints.Builder()
                .setRequiredNetworkType(
                    if (wifiOnly) NetworkType.UNMETERED else NetworkType.CONNECTED
                )
                .build()

            val request = OneTimeWorkRequestBuilder<AthrAudioSyncWorker>()
                .setConstraints(constraints)
                .build()

            WorkManager.getInstance(context).enqueueUniqueWork(
                UNIQUE_WORK_NAME,
                ExistingWorkPolicy.REPLACE,
                request
            )
        }
    }
}
