package com.localarchive.local_chat_archive

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL

class MainActivity : FlutterActivity() {
    private val importChannelName = "com.localarchive.local_chat_archive/chat_import"
    private val pickArchiveRequest = 4017
    private val exportTemplateRequest = 4018
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingTemplateContent: String? = null
    private val remoteChannelName = "com.localarchive.local_chat_archive/remote_sync"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.localarchive.local_chat_archive/install_info"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getLastInstallTime") {
                try {
                    val packageInfo = packageManager.getPackageInfo(packageName, 0)
                    result.success(packageInfo.lastUpdateTime)
                } catch (error: Exception) {
                    result.error("INSTALL_TIME_UNAVAILABLE", error.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            remoteChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "loadRemoteConfig" -> result.success(loadRemoteConfig())
                "saveRemoteConfig" -> saveRemoteConfig(
                    call.argument<String>("serverUrl"),
                    call.argument<String>("deviceToken"),
                    result
                )
                "syncRemoteArchive" -> Thread {
                    try {
                        val value = syncRemoteArchive()
                        runOnUiThread { result.success(value) }
                    } catch (error: Exception) {
                        runOnUiThread {
                            result.error(
                                "REMOTE_SYNC_FAILED",
                                error.message ?: "远程同步失败",
                                null
                            )
                        }
                    }
                }.start()
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            importChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickChatArchive" -> openArchivePicker(result)
                "saveImportedArchive" -> saveImportedArchive(
                    call.argument<String>("content"),
                    call.argument<String>("fileName"),
                    result
                )
                "loadImportedArchive" -> result.success(loadSavedArchive())
                "exportChatTemplate" -> exportChatTemplate(
                    call.argument<String>("fileName"),
                    call.argument<String>("content"),
                    result
                )
                else -> result.notImplemented()
            }
        }
    }

    private fun openArchivePicker(result: MethodChannel.Result) {
        if (pendingImportResult != null) {
            result.error("IMPORT_IN_PROGRESS", "已有文件选择正在进行", null)
            return
        }
        pendingImportResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("application/json", "application/x-ndjson", "text/plain")
            )
        }
        try {
            startActivityForResult(intent, pickArchiveRequest)
        } catch (error: Exception) {
            pendingImportResult = null
            result.error("PICKER_UNAVAILABLE", error.message, null)
        }
    }

    @Deprecated("Deprecated in Android API; FlutterActivity compatibility path")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == exportTemplateRequest) {
            finishTemplateExport(resultCode, data)
            return
        }
        if (requestCode != pickArchiveRequest) return
        val result = pendingImportResult ?: return
        pendingImportResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }
        try {
            val uri = data.data!!
            val content = contentResolver.openInputStream(uri)?.bufferedReader()
                ?.use { it.readText() }
                ?: throw IllegalArgumentException("无法读取所选文件")
            val fileName = queryFileName(uri) ?: "聊天记录.json"
            result.success(
                mapOf(
                    "content" to content,
                    "fileName" to fileName,
                    "byteLength" to content.toByteArray(Charsets.UTF_8).size
                )
            )
        } catch (error: Exception) {
            result.error("IMPORT_READ_FAILED", error.message, null)
        }
    }

    private fun saveImportedArchive(
        content: String?,
        fileName: String?,
        result: MethodChannel.Result
    ) {
        if (content == null) {
            result.error("IMPORT_SAVE_FAILED", "缺少聊天记录内容", null)
            return
        }
        try {
            val savedFile = File(filesDir, "imported_chat_archive.json")
            savedFile.writeText(content, Charsets.UTF_8)
            getSharedPreferences("chat_import", MODE_PRIVATE).edit()
                .putString("fileName", fileName ?: "聊天记录.json")
                .apply()
            result.success(null)
        } catch (error: Exception) {
            result.error("IMPORT_SAVE_FAILED", error.message, null)
        }
    }

    private fun exportChatTemplate(
        fileName: String?,
        content: String?,
        result: MethodChannel.Result
    ) {
        if (pendingExportResult != null) {
            result.error("EXPORT_IN_PROGRESS", "已有模板导出正在进行", null)
            return
        }
        if (content == null) {
            result.error("EXPORT_FAILED", "缺少模板内容", null)
            return
        }
        pendingExportResult = result
        pendingTemplateContent = content
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, fileName ?: "聊天记录导入模板.json")
        }
        try {
            startActivityForResult(intent, exportTemplateRequest)
        } catch (error: Exception) {
            pendingExportResult = null
            pendingTemplateContent = null
            result.error("EXPORT_FAILED", error.message, null)
        }
    }

    private fun finishTemplateExport(resultCode: Int, data: Intent?) {
        val result = pendingExportResult ?: return
        val content = pendingTemplateContent
        pendingExportResult = null
        pendingTemplateContent = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(false)
            return
        }
        try {
            contentResolver.openOutputStream(data.data!!, "w")?.bufferedWriter()
                ?.use { it.write(content ?: "") }
                ?: throw IllegalArgumentException("无法保存模板文件")
            result.success(true)
        } catch (error: Exception) {
            result.error("EXPORT_FAILED", error.message, null)
        }
    }

    private fun loadSavedArchive(): Map<String, Any>? {
        val file = File(filesDir, "imported_chat_archive.json")
        if (!file.exists()) return null
        val content = file.readText(Charsets.UTF_8)
        val fileName = getSharedPreferences("chat_import", MODE_PRIVATE)
            .getString("fileName", "聊天记录.json") ?: "聊天记录.json"
        return mapOf(
            "content" to content,
            "fileName" to fileName,
            "byteLength" to file.length()
        )
    }

    private fun queryFileName(uri: Uri): String? {
        contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (index >= 0 && cursor.moveToFirst()) return cursor.getString(index)
        }
        return null
    }

    private fun loadRemoteConfig(): Map<String, Any?> {
        val preferences = getSharedPreferences("remote_sync", MODE_PRIVATE)
        return mapOf(
            "serverUrl" to (preferences.getString("serverUrl", "") ?: ""),
            "deviceToken" to (preferences.getString("deviceToken", "") ?: ""),
            "lastVersion" to if (preferences.contains("lastVersion"))
                preferences.getInt("lastVersion", 0) else null,
            "lastSyncedAt" to preferences.getString("lastSyncedAt", null)
        )
    }

    private fun saveRemoteConfig(
        serverUrl: String?,
        deviceToken: String?,
        result: MethodChannel.Result
    ) {
        if (serverUrl.isNullOrBlank() || deviceToken.isNullOrBlank()) {
            result.error("REMOTE_CONFIG_INVALID", "服务器地址和设备同步密钥不能为空", null)
            return
        }
        getSharedPreferences("remote_sync", MODE_PRIVATE).edit()
            .putString("serverUrl", serverUrl.trim().trimEnd('/'))
            .putString("deviceToken", deviceToken.trim())
            .remove("lastVersion")
            .remove("lastSyncedAt")
            .apply()
        result.success(null)
    }

    private fun syncRemoteArchive(): Map<String, Any> {
        val preferences = getSharedPreferences("remote_sync", MODE_PRIVATE)
        val serverUrl = preferences.getString("serverUrl", null)
            ?: throw IllegalStateException("尚未配置远程服务器")
        val deviceToken = preferences.getString("deviceToken", null)
            ?: throw IllegalStateException("尚未配置设备同步密钥")
        val connection = openAuthorizedConnection(
            URL("$serverUrl/api/sync/archive"),
            deviceToken
        )
        connection.requestMethod = "GET"
        connection.connectTimeout = 12_000
        connection.readTimeout = 30_000
        try {
            val status = connection.responseCode
            if (status == HttpURLConnection.HTTP_UNAUTHORIZED) {
                throw IllegalStateException("设备同步密钥无效")
            }
            if (status !in 200..299) {
                val message = connection.errorStream?.bufferedReader()?.use { it.readText() }
                throw IllegalStateException("服务器返回错误 $status${message?.let { "：$it" } ?: ""}")
            }
            val envelopeText = connection.inputStream.bufferedReader(Charsets.UTF_8)
                .use { it.readText() }
            val envelope = JSONObject(envelopeText)
            val version = envelope.optInt("version", 0)
            val updatedAt = envelope.optString("updatedAt", "")
            val archive = envelope.getJSONObject("archive")
            localizeRemoteMedia(archive, serverUrl, deviceToken)
            val content = archive.toString(2)
            val savedFile = File(filesDir, "imported_chat_archive.json")
            savedFile.writeText(content, Charsets.UTF_8)
            getSharedPreferences("chat_import", MODE_PRIVATE).edit()
                .putString("fileName", "远程聊天记录.json")
                .apply()
            preferences.edit()
                .putInt("lastVersion", version)
                .putString("lastSyncedAt", updatedAt)
                .apply()
            return mapOf(
                "content" to content,
                "fileName" to "远程聊天记录.json",
                "byteLength" to content.toByteArray(Charsets.UTF_8).size,
                "version" to version,
                "updatedAt" to updatedAt,
                "changed" to true
            )
        } finally {
            connection.disconnect()
        }
    }

    private fun localizeRemoteMedia(
        value: Any?,
        serverUrl: String,
        deviceToken: String
    ) {
        when (value) {
            is JSONObject -> {
                val keys = value.keys().asSequence().toList()
                for (key in keys) {
                    val item = value.opt(key)
                    if (item is String &&
                        key in setOf("accountAvatar", "avatarAsset", "mediaAsset") &&
                        item.startsWith("/media/")) {
                        value.put(key, downloadMedia(serverUrl, item, deviceToken))
                    } else {
                        localizeRemoteMedia(item, serverUrl, deviceToken)
                    }
                }
            }
            is JSONArray -> {
                for (index in 0 until value.length()) {
                    localizeRemoteMedia(value.opt(index), serverUrl, deviceToken)
                }
            }
        }
    }

    private fun downloadMedia(
        serverUrl: String,
        remotePath: String,
        deviceToken: String
    ): String {
        val mediaDirectory = File(filesDir, "remote_media").apply { mkdirs() }
        val safeName = File(URI(remotePath).path).name
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
        if (safeName.isBlank()) throw IllegalArgumentException("远程媒体文件名无效")
        val target = File(mediaDirectory, safeName)
        val rootPath = mediaDirectory.canonicalFile.toPath()
        if (!target.canonicalFile.toPath().startsWith(rootPath)) {
            throw SecurityException("远程媒体路径无效")
        }
        if (target.exists() && target.length() > 0) return target.absolutePath
        val connection = openAuthorizedConnection(
            URL("$serverUrl$remotePath"),
            deviceToken
        )
        connection.requestMethod = "GET"
        connection.connectTimeout = 12_000
        connection.readTimeout = 30_000
        try {
            if (connection.responseCode !in 200..299) {
                throw IllegalStateException("无法下载远程图片：${connection.responseCode}")
            }
            val expectedLength = connection.contentLengthLong
            if (expectedLength > 8L * 1024L * 1024L) {
                throw IllegalStateException("远程图片超过 8 MB")
            }
            val temporary = File(mediaDirectory, "$safeName.download")
            var total = 0L
            BufferedInputStream(connection.inputStream).use { input ->
                temporary.outputStream().buffered().use { output ->
                    val buffer = ByteArray(16 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > 8L * 1024L * 1024L) {
                            throw IllegalStateException("远程图片超过 8 MB")
                        }
                        output.write(buffer, 0, read)
                    }
                }
            }
            if (target.exists()) target.delete()
            if (!temporary.renameTo(target)) {
                temporary.copyTo(target, overwrite = true)
                temporary.delete()
            }
            return target.absolutePath
        } finally {
            connection.disconnect()
        }
    }

    private fun openAuthorizedConnection(
        url: URL,
        deviceToken: String
    ): HttpURLConnection {
        return (url.openConnection() as HttpURLConnection).apply {
            setRequestProperty("Authorization", "Bearer $deviceToken")
            setRequestProperty("Accept", "application/json")
            instanceFollowRedirects = false
        }
    }
}
