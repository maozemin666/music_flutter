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
        private const val DEFAULT_TARGET_DIR_NAME = "M-Music"

        private const val DEFAULT_APP_VERSION = "1.0.0"
        private const val DEFAULT_SEARCH_SIZE = 10
        private const val DEFAULT_QUALITY = "lowest"

        private const val MIME_AUDIO = "audio/*"
        private const val MIME_OCTET = "application/octet-stream"
        private const val MEDIA_RELATIVE_MUSIC = "Music"
        private const val MEDIA_RELATIVE_DOWNLOAD = "Download"
    }

    private val bgExecutor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initPython()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                METHOD_SEARCH -> {
                    val keyword = call.argument<String>("keyword") ?: ""
                    if (keyword.isBlank()) {
                        result.error(
                            ERROR_INVALID_ARGS, "keyword is required", null
                        ); return@setMethodCallHandler
                    }
                    val sources: List<String>? = call.argument<List<String>>("sources")
                    val searchSize: Int = call.argument<Int>("searchSize") ?: DEFAULT_SEARCH_SIZE
                    val quality: String = call.argument<String>("quality") ?: DEFAULT_QUALITY
                    searchSongs(keyword, sources, searchSize, quality, result)
                }

                METHOD_DOWNLOAD -> {
                    val songJson = call.argument<String>("songJson") ?: ""
                    if (songJson.isBlank()) {
                        result.error(
                            ERROR_INVALID_ARGS, "songJson is required", null
                        ); return@setMethodCallHandler
                    }
                    downloadSong(
                        songJson, call.argument<String>("quality") ?: DEFAULT_QUALITY, result
                    )
                }

                METHOD_GET_VERSION -> getMusicDlVersion(result)
                METHOD_GET_APP_VERSION -> getAppVersion(result)
                METHOD_PARSE_PLAYLIST -> {
                    val url = call.argument<String>("playlistUrl") ?: ""
                    if (url.isBlank()) {
                        result.error(
                            ERROR_INVALID_ARGS, "playlistUrl is required", null
                        ); return@setMethodCallHandler
                    }
                    parsePlaylist(url, result)
                }

                METHOD_BATCH_DOWNLOAD -> {
                    val songsJson = call.argument<String>("songsJson") ?: ""
                    if (songsJson.isBlank()) {
                        result.error(
                            ERROR_INVALID_ARGS, "songsJson is required", null
                        ); return@setMethodCallHandler
                    }
                    batchDownload(
                        songsJson, call.argument<String>("quality") ?: DEFAULT_QUALITY, result
                    )
                }

                METHOD_SET_DOWNLOAD_DIR -> {
                    val dir = call.argument<String>("dir") ?: ""
                    if (dir.isBlank()) {
                        result.error(
                            ERROR_INVALID_ARGS, "dir is required", null
                        ); return@setMethodCallHandler
                    }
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
                val defaultTargetDir = File(
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                    DEFAULT_TARGET_DIR_NAME
                ).absolutePath
                downloadDir = defaultTargetDir
                Python.getInstance().getModule(PYTHON_MODULE).callAttr("set_download_dir", cacheDir)
                Log.i(TAG, "Cache: $cacheDir, Target: $downloadDir")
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

    // ---- Python 调用 ----

    private fun searchSongs(
        keyword: String,
        sources: List<String>?,
        searchSize: Int,
        quality: String,
        result: MethodChannel.Result
    ) {
        runOnBg({
            val module = getPyModule()
            val jsonResult = if (sources != null && sources.isNotEmpty()) module.callAttr(
                METHOD_SEARCH, keyword, sources, searchSize, quality
            )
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
            result.success(
                packageManager.getPackageInfo(packageName, 0).versionName ?: DEFAULT_APP_VERSION
            )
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
                val jsonStr =
                    getPyModule().callAttr("batch_download", songsJson, quality).toString()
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
        if (downloadDir.isEmpty()) downloadDir =
            getExternalFilesDir(null)?.absolutePath ?: filesDir.absolutePath
        result.success(downloadDir)
    }

    // ---- MediaStore 注册（音乐播放器自动扫描） ----

    private fun extractSubfolder(): String {
        val externalRoot = Environment.getExternalStorageDirectory().absolutePath
        val relative = downloadDir.removePrefix("$externalRoot/")
        val parts = relative.split("/")
        return if (parts.size > 1) parts.drop(1).joinToString("/") else (parts.firstOrNull()
            ?: DEFAULT_TARGET_DIR_NAME)
    }

    /** 音频 → MediaStore.Audio（Music 目录），音乐播放器自动可见 */
    private fun registerAudioToMediaStore(cachePath: String): String {
        if (cachePath.isEmpty()) return cachePath
        val cacheFile = File(cachePath)
        if (!cacheFile.exists()) return cachePath

        val relativePath = "$MEDIA_RELATIVE_MUSIC/${extractSubfolder()}"
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, cacheFile.name)
            put(MediaStore.Audio.Media.MIME_TYPE, MIME_AUDIO)
            put(MediaStore.Audio.Media.RELATIVE_PATH, "$relativePath/")
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        return writeMediaStore(
            cacheFile,
            values,
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            MediaStore.Audio.Media.IS_PENDING,
            "audio",
            relativePath
        )
    }

    /** 歌词 → MediaStore.Files（Download 目录），文件管理器可见 */
    private fun registerLrcToMediaStore(cachePath: String): String {
        if (cachePath.isEmpty()) return cachePath
        val cacheFile = File(cachePath)
        if (!cacheFile.exists()) return cachePath

        val relativePath = "$MEDIA_RELATIVE_DOWNLOAD/${extractSubfolder()}"
        val values = ContentValues().apply {
            put(MediaStore.Files.FileColumns.DISPLAY_NAME, cacheFile.name)
            put(MediaStore.Files.FileColumns.MIME_TYPE, MIME_OCTET)
            put(MediaStore.Files.FileColumns.RELATIVE_PATH, "$relativePath/")
            put(
                MediaStore.Files.FileColumns.MEDIA_TYPE,
                MediaStore.Files.FileColumns.MEDIA_TYPE_NONE
            )
            put(MediaStore.Files.FileColumns.IS_PENDING, 1)
        }
        return writeMediaStore(
            cacheFile,
            values,
            MediaStore.Files.getContentUri("external"),
            MediaStore.Files.FileColumns.IS_PENDING,
            "lrc",
            relativePath
        )
    }

    private fun writeMediaStore(
        cacheFile: File,
        values: ContentValues,
        contentUri: android.net.Uri,
        pendingKey: String,
        logTag: String,
        relativePath: String
    ): String {
        try {
            val uri = contentResolver.insert(contentUri, values) ?: return cacheFile.absolutePath
            contentResolver.openOutputStream(uri)?.use { out ->
                cacheFile.inputStream().use { it.copyTo(out) }
            }
            values.clear()
            values.put(pendingKey, 0)
            contentResolver.update(uri, values, null, null)

            cacheFile.delete()
            cacheFile.parentFile?.let { p ->
                if (p.isDirectory && p.list()?.isEmpty() == true) p.delete()
            }
            val result = "$relativePath/${cacheFile.name}"
            Log.i(TAG, "MediaStore $logTag: ${cacheFile.absolutePath} -> $result")
            return result
        } catch (e: Exception) {
            Log.w(TAG, "MediaStore $logTag failed, keeping in cache", e)
            return cacheFile.absolutePath
        }
    }

    // ---- 结果处理 ----

    private fun processDownloadResult(jsonStr: String): String {
        try {
            val obj = JSONObject(jsonStr)
            if (obj.optString("status") == RESPONSE_OK) {
                obj.optString("savePath", "").takeIf { it.isNotEmpty() }
                    ?.let { obj.put("savePath", registerAudioToMediaStore(it)) }
                obj.optString("lrcPath", "").takeIf { it.isNotEmpty() }
                    ?.let { obj.put("lrcPath", registerLrcToMediaStore(it)) }
            }
            return obj.toString()
        } catch (e: Exception) {
            return jsonStr
        }
    }

    private fun processBatchDownloadResult(jsonStr: String): String {
        try {
            val obj = JSONObject(jsonStr)
            obj.optJSONArray("results")?.let { results ->
                for (i in 0 until results.length()) {
                    val item = results.getJSONObject(i)
                    if (item.optString("status") == RESPONSE_OK) {
                        item.optString("savePath", "").takeIf { it.isNotEmpty() }
                            ?.let { item.put("savePath", registerAudioToMediaStore(it)) }
                        item.optString("lrcPath", "").takeIf { it.isNotEmpty() }
                            ?.let { item.put("lrcPath", registerLrcToMediaStore(it)) }
                    }
                }
            }
            return obj.toString()
        } catch (e: Exception) {
            return jsonStr
        }
    }
}
