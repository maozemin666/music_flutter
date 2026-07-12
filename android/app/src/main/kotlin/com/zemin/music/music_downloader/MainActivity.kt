package com.zemin.music.music_downloader

import android.util.Log
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Flutter 入口 Activity，同时作为 Flutter <-> Python (Chaquopy) 的桥梁. */
class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MusicDL"
        private const val CHANNEL = "com.zemin.music.music_downloader/python"
    }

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
                    searchSongs(keyword, sources, searchSize, result)
                }

                "download" -> {
                    val songJson = call.argument<String>("songJson") ?: ""
                    if (songJson.isBlank()) {
                        result.error("INVALID_ARGS", "songJson is required", null)
                        return@setMethodCallHandler
                    }
                    downloadSong(songJson, result)
                }

                "getVersion" -> {
                    getMusicDlVersion(result)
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
                    batchDownload(songsJson, result)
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
            // Pass download directory to Python helper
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

    private fun searchSongs(keyword: String, sources: List<String>?, searchSize: Int, result: MethodChannel.Result) {
        try {
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val jsonResult = if (sources != null && sources.isNotEmpty()) {
                module.callAttr("search", keyword, sources, searchSize)
            } else {
                module.callAttr("search", keyword, null, searchSize)
            }
            val jsonStr = jsonResult.toString()
            result.success(jsonStr)
        } catch (e: Exception) {
            Log.e(TAG, "search error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }

    private fun downloadSong(songJson: String, result: MethodChannel.Result) {
        try {
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val jsonResult = module.callAttr("download", songJson)
            val jsonStr = jsonResult.toString()
            result.success(jsonStr)
        } catch (e: Exception) {
            Log.e(TAG, "download error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }

    private fun getMusicDlVersion(result: MethodChannel.Result) {
        try {
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val version = module.callAttr("get_version").toString()
            result.success(version)
        } catch (e: Exception) {
            Log.e(TAG, "getVersion error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }

    private fun parsePlaylist(playlistUrl: String, result: MethodChannel.Result) {
        try {
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val jsonResult = module.callAttr("parse_playlist", playlistUrl)
            val jsonStr = jsonResult.toString()
            result.success(jsonStr)
        } catch (e: Exception) {
            Log.e(TAG, "parsePlaylist error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }

    private fun batchDownload(songsJson: String, result: MethodChannel.Result) {
        try {
            val py = Python.getInstance()
            val module = py.getModule("music_helper")
            val jsonResult = module.callAttr("batch_download", songsJson)
            val jsonStr = jsonResult.toString()
            result.success(jsonStr)
        } catch (e: Exception) {
            Log.e(TAG, "batchDownload error", e)
            result.error("PYTHON_ERROR", e.message ?: "Unknown error", null)
        }
    }
}