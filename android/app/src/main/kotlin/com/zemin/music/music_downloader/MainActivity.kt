package com.zemin.music.music_downloader

import android.content.ContentValues
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Log
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MusicDL"
        private const val CHANNEL = "com.zemin.music.music_downloader/python"
        private const val PYTHON_MODULE = "music_helper"

        private const val METHOD_SEARCH = "search"
        private const val METHOD_DOWNLOAD = "download"
        private const val METHOD_GET_VERSION = "getVersion"
        private const val METHOD_GET_APP_VERSION = "getAppVersion"
        private const val METHOD_PARSE_PLAYLIST = "parsePlaylist"
        private const val METHOD_BATCH_DOWNLOAD = "batchDownload"
        private const val METHOD_SET_DOWNLOAD_DIR = "setDownloadDir"
        private const val METHOD_GET_DOWNLOAD_DIR = "getDownloadDir"

        private const val ERROR_INVALID_ARGS = "INVALID_ARGS"
        private const val ERROR_PYTHON = "PYTHON_ERROR"
        private const val RESPONSE_OK = "ok"

        private const val CACHE_DIR_NAME = "M-Music"
        private const val MEDIA_RELATIVE_PATH = "Download/M-Music"

        private const val DEFAULT_APP_VERSION = "1.0.0"
        private const val DEFAULT_SEARCH_SIZE = 10
        private const val DEFAULT_QUALITY = "lowest"
    }

    private val bgExecutor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initPython()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    METHOD_SEARCH -> {
                        val keyword = call.argument<String>("keyword") ?: ""
                        if (keyword.isBlank()) { result.error(ERROR_INVALID_ARGS, "keyword is required", null); return@setMethodCallHandler }
                        val sources: List<String>? = call.argument<List<String>>("sources")
                        val searchSize: Int = call.argument<Int>("searchSize") ?: DEFAULT_SEARCH_SIZE
                        val quality: String = call.argument<String>("quality") ?: DEFAULT_QUALITY
                        searchSongs(keyword, sources, searchSize, quality, result)
                    }
                    METHOD_DOWNLOAD -> {
                        val songJson = call.argument<String>("songJson") ?: ""
                        if (songJson.isBlank()) { result.error(ERROR_INVALID_ARGS, "songJson is required", null); return@setMethodCallHandler }
                        downloadSong(songJson, call.argument<String>("quality") ?: DEFAULT_QUALITY, result)
                    }
                    METHOD_GET_VERSION -> getMusicDlVersion(result)
                    METHOD_GET_APP_VERSION -> getAppVersion(result)
                    METHOD_PARSE_PLAYLIST -> {
                        val url = call.argument<String>("playlistUrl") ?: ""
                        if (url.isBlank()) { result.error(ERROR_INVALID_ARGS, "playlistUrl is required", null); return@setMethodCallHandler }
                        parsePlaylist(url, result)
                    }
                    METHOD_BATCH_DOWNLOAD -> {
                        val songsJson = call.argument<String>("songsJson") ?: ""
                        if (songsJson.isBlank()) { result.error(ERROR_INVALID_ARGS, "songsJson is required", null); return@setMethodCallHandler }
                        batchDownload(songsJson, call.argument<String>("quality") ?: DEFAULT_QUALITY, result)
                    }
                    METHOD_SET_DOWNLOAD_DIR -> {
                        val dir = call.argument<String>("dir") ?: ""
                        if (dir.isBlank()) { result.error(ERROR_INVALID_ARGS, "dir is required", null); return@setMethodCallHandler }
                        setDownloadDir(dir, result)
                    }
                    METHOD_GET_DOWNLOAD_DIR -> getDownloadDir(result)
                    else -> result.notImplemented()
                }
            }
    }

    // ---- Python 初始化 ----

    private fun initPython() {
        if (!Python.isStarted()) {
            Python.start(AndroidPlatform(this))
            try {
                cacheDir = File(getExternalFilesDir(null), CACHE_DIR_NAME).absolutePath
                cleanCacheDir(cacheDir)
                downloadDir = MEDIA_RELATIVE_PATH
                getPyModule().callAttr("set_download_dir", cacheDir)
                Log.i(TAG, "Cache: $cacheDir, MediaStore: $downloadDir")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to init Python", e)
            }
        }
    }

    private fun runOnBg(block: () -> String, result: MethodChannel.Result) {
        bgExecutor.execute {
            try {
                val jsonStr = block()
                mainHandler.post { result.success(jsonStr) }
            } catch (e: Exception) {
                mainHandler.post { result.error(ERROR_PYTHON, e.message, null) }
            }
        }
    }

    private fun getPyModule() = Python.getInstance().getModule(PYTHON_MODULE)

    /** 递归删除缓存目录下所有文件，防止残留堆积。 */
    private fun cleanCacheDir(dirPath: String) {
        try {
            val dir = File(dirPath)
            if (!dir.exists() || !dir.isDirectory) return
            dir.listFiles()?.forEach { file ->
                if (file.isFile) file.delete()
                else if (file.isDirectory) file.deleteRecursively()
            }
            Log.i(TAG, "Cleaned cache: $dirPath")
        } catch (e: Exception) {
            Log.w(TAG, "Cache cleanup failed", e)
        }
    }

    // ---- Python 调用 ----

    private fun searchSongs(keyword: String, sources: List<String>?, searchSize: Int, quality: String, result: MethodChannel.Result) {
        runOnBg({
            val module = getPyModule()
            val jsonResult = if (sources != null && sources.isNotEmpty())
                module.callAttr(METHOD_SEARCH, keyword, sources, searchSize, quality)
            else module.callAttr(METHOD_SEARCH, keyword, null, searchSize, quality)
            jsonResult.toString()
        }, result)
    }

    private fun downloadSong(songJson: String, quality: String, result: MethodChannel.Result) {
        bgExecutor.execute {
            try {
                val jsonStr = getPyModule().callAttr(METHOD_DOWNLOAD, songJson, quality).toString()
                mainHandler.post { result.success(processDownloadResult(jsonStr)) }
            } catch (e: Exception) {
                mainHandler.post { result.error(ERROR_PYTHON, e.message, null) }
            }
        }
    }

    private fun getMusicDlVersion(result: MethodChannel.Result) {
        runOnBg({ getPyModule().callAttr("get_version").toString() }, result)
    }

    private fun getAppVersion(result: MethodChannel.Result) {
        try {
            result.success(packageManager.getPackageInfo(packageName, 0).versionName ?: DEFAULT_APP_VERSION)
        } catch (e: Exception) {
            result.success(DEFAULT_APP_VERSION)
        }
    }

    private fun parsePlaylist(playlistUrl: String, result: MethodChannel.Result) {
        runOnBg({ getPyModule().callAttr("parse_playlist", playlistUrl).toString() }, result)
    }

    private fun batchDownload(songsJson: String, quality: String, result: MethodChannel.Result) {
        bgExecutor.execute {
            try {
                val jsonStr = getPyModule().callAttr("batch_download", songsJson, quality).toString()
                mainHandler.post { result.success(processBatchDownloadResult(jsonStr)) }
            } catch (e: Exception) {
                mainHandler.post { result.error(ERROR_PYTHON, e.message, null) }
            }
        }
    }

    // ---- 目录管理 ----

    private var cacheDir: String = ""
    private var downloadDir: String = ""

    private fun setDownloadDir(dir: String, result: MethodChannel.Result) {
        downloadDir = dir
        result.success(RESPONSE_OK)
    }

    private fun getDownloadDir(result: MethodChannel.Result) {
        if (downloadDir.isEmpty()) downloadDir = MEDIA_RELATIVE_PATH
        result.success(downloadDir)
    }

    // ---- MediaStore.Files 统一写入（零权限） ----

    /** 通过 MediaStore.Files 写入 Download/M-Music/，音频和歌词同一目录。成功删除缓存。 */
    private fun moveToMediaStore(cachePath: String): String {
        if (cachePath.isEmpty()) return cachePath
        val cacheFile = File(cachePath)
        if (!cacheFile.exists()) {
            Log.w(TAG, "MediaStore: file not found: $cachePath")
            return cachePath
        }

        val displayName = cacheFile.name
        val isLrc = displayName.endsWith(".lrc")
        val mimeType = if (isLrc) "application/octet-stream" else "audio/*"

        val values = ContentValues().apply {
            put(MediaStore.Files.FileColumns.DISPLAY_NAME, displayName)
            put(MediaStore.Files.FileColumns.MIME_TYPE, mimeType)
            put(MediaStore.Files.FileColumns.RELATIVE_PATH, "$MEDIA_RELATIVE_PATH/")
            put(MediaStore.Files.FileColumns.MEDIA_TYPE, MediaStore.Files.FileColumns.MEDIA_TYPE_NONE)
            put(MediaStore.Files.FileColumns.IS_PENDING, 1)
        }

        try {
            val uri = contentResolver.insert(MediaStore.Files.getContentUri("external"), values)
                ?: return cacheFile.absolutePath

            contentResolver.openOutputStream(uri)?.use { out ->
                cacheFile.inputStream().use { it.copyTo(out) }
            }
            values.clear()
            values.put(MediaStore.Files.FileColumns.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)

            cacheFile.delete()
            cacheFile.parentFile?.let { p -> if (p.isDirectory && p.list()?.isEmpty() == true) p.delete() }

            val result = "$MEDIA_RELATIVE_PATH/$displayName"
            Log.i(TAG, "MediaStore: $cachePath -> $result")
            return result
        } catch (e: Exception) {
            Log.w(TAG, "MediaStore failed, keeping in cache", e)
            return cacheFile.absolutePath
        }
    }

    private fun processDownloadResult(jsonStr: String): String {
        try {
            val obj = JSONObject(jsonStr)
            if (obj.optString("status") == RESPONSE_OK) {
                obj.optString("savePath", "").takeIf { it.isNotEmpty() }?.let { obj.put("savePath", moveToMediaStore(it)) }
                obj.optString("lrcPath", "").takeIf { it.isNotEmpty() }?.also { Log.i(TAG, "Processing LRC: $it") }?.let { obj.put("lrcPath", moveToMediaStore(it)) }
            } else {
                Log.w(TAG, "Download failed: $jsonStr")
            }
            return obj.toString()
        } catch (e: Exception) { return jsonStr }
    }

    private fun processBatchDownloadResult(jsonStr: String): String {
        try {
            val obj = JSONObject(jsonStr)
            obj.optJSONArray("results")?.let { results ->
                for (i in 0 until results.length()) {
                    val item = results.getJSONObject(i)
                    if (item.optString("status") == RESPONSE_OK) {
                        item.optString("savePath", "").takeIf { it.isNotEmpty() }?.let { item.put("savePath", moveToMediaStore(it)) }
                        item.optString("lrcPath", "").takeIf { it.isNotEmpty() }?.let { item.put("lrcPath", moveToMediaStore(it)) }
                    }
                }
            }
            return obj.toString()
        } catch (e: Exception) { return jsonStr }
    }
}
