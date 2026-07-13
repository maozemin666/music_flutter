package com.zemin.music.music_downloader

import android.os.Handler
import android.os.Looper
import android.util.Log
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Flutter 入口 Activity，同时作为 Flutter <-> Python (Chaquopy) 的桥梁. */
class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MusicDL"
        private const val CHANNEL = "com.zemin.music.music_downloader/python"
    }

    // 后台线程池，避免 Python 调用阻塞主线程导致 ANR
    private val bgExecutor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        initPython()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "search" -> {
                    val keyword = call.argument<String>("keyword") ?: ""
                    if (keyword.isBlank()) {
                        result.error("INVALID_ARGS", "keyword is required", null)
                        return@setMethodCallHandler
                    }
                    val sources: List<String>? = call.argument<List<String>>("sources")
                    val searchSize: Int = call.argument<Int>("searchSize") ?: 10
                    val quality: String = call.argument<String>("quality") ?: "lowest"
                    searchSongs(keyword, sources, searchSize, quality, result)
                }

                "download" -> {
                    val songJson = call.argument<String>("songJson") ?: ""
                    if (songJson.isBlank()) {
                        result.error("INVALID_ARGS", "songJson is required", null)
                        return@setMethodCallHandler
                    }
                    val quality: String = call.argument<String>("quality") ?: "lowest"
                    downloadSong(songJson, quality, result)
                }

                "getVersion" -> {
                    getMusicDlVersion(result)
                }

                "getAppVersion" -> {
                    getAppVersion(result)
                }

                "parsePlaylist" -> {
                    val playlistUrl = call.argument<String>("playlistUrl") ?: ""
                    if (playlistUrl.isBlank()) {
                        result.error("INVALID_ARGS", "playlistUrl is required", null)
                        return@setMethodCallHandler
                    }
                    parsePlaylist(playlistUrl, result)
                }

                "batchDownload" -> {
                    val songsJson = call.argument<String>("songsJson") ?: ""
                    if (songsJson.isBlank()) {
                        result.error("INVALID_ARGS", "songsJson is required", null)
                        return@setMethodCallHandler
                    }
                    val quality: String = call.argument<String>("quality") ?: "lowest"
                    batchDownload(songsJson, quality, result)
                }

                "setDownloadDir" -> {
                    val dir = call.argument<String>("dir") ?: ""
                    if (dir.isBlank()) {
                        result.error("INVALID_ARGS", "dir is required", null)
                        return@setMethodCallHandler
                    }
                    setDownloadDir(dir, result)
                }

                "getDownloadDir" -> {
                    getDownloadDir(result)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun initPython() {
        if (!Python.isStarted()) {
            Python.start(AndroidPlatform(this))
            try {
                val downloadDir = getExternalFilesDir(null)?.absolutePath ?: filesDir.absolutePath
                val py = Python.getInstance()
                val module = py.getModule("music_helper")
                module.callAttr("set_download_dir", downloadDir)
                Log.i(TAG, "Download dir: $downloadDir")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to set download dir", e)
            }
        }
    }

    /** 在后台线程执行耗时 Python 调用，结果通过 result 回传主线程. */
    private fun runOnBg(block: () -> String, result: MethodChannel.Result) {
        bgExecutor.execute {
            try {
                val jsonStr = block()
                mainHandler.post { result.success(jsonStr) }
            } catch (e: Exception) {
                Log.e(TAG, "Python error", e)
                mainHandler.post { result.error("PYTHON_ERROR", e.message ?: "Unknown error", null) }
            }
        }
    }

    private fun searchSongs(keyword: String, sources: List<String>?, searchSize: Int, quality: String, result: MethodChannel.Result) {
        runOnBg({
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val jsonResult = if (sources != null && sources.isNotEmpty()) {
                module.callAttr("search", keyword, sources, searchSize, quality)
            } else {
                module.callAttr("search", keyword, null, searchSize, quality)
            }
            jsonResult.toString()
        }, result)
    }

    private fun downloadSong(songJson: String, quality: String, result: MethodChannel.Result) {
        runOnBg({
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            module.callAttr("download", songJson, quality).toString()
        }, result)
    }

    private fun getMusicDlVersion(result: MethodChannel.Result) {
        runOnBg({ Python.getInstance().getModule("music_helper").callAttr("get_version").toString() }, result)
    }

    private fun getAppVersion(result: MethodChannel.Result) {
        try {
            val info = packageManager.getPackageInfo(packageName, 0)
            result.success(info.versionName ?: "1.0.0")
        } catch (e: Exception) {
            result.success("1.0.0")
        }
    }

    private fun parsePlaylist(playlistUrl: String, result: MethodChannel.Result) {
        runOnBg({
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            module.callAttr("parse_playlist", playlistUrl).toString()
        }, result)
    }

    private fun batchDownload(songsJson: String, quality: String, result: MethodChannel.Result) {
        runOnBg({
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            module.callAttr("batch_download", songsJson, quality).toString()
        }, result)
    }

    private var downloadDir: String = ""

    private fun setDownloadDir(dir: String, result: MethodChannel.Result) {
        try {
            downloadDir = dir
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            module.callAttr("set_download_dir", dir)
            result.success("ok")
        } catch (e: Exception) {
            Log.e(TAG, "setDownloadDir error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }

    private fun getDownloadDir(result: MethodChannel.Result) {
        try {
            if (downloadDir.isEmpty()) {
                downloadDir = getExternalFilesDir(null)?.absolutePath ?: filesDir.absolutePath
            }
            result.success(downloadDir)
        } catch (e: Exception) {
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }
}
