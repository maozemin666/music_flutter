/// 封装 Flutter MethodChannel，提供与 Android Python (Chaquopy + musicdl) 通信的接口.
///
/// Channel: `com.zemin.music.music_downloader/python`
/// 方法: `search`, `download`, `parsePlaylist`, `batchDownload`, `getVersion`

import 'dart:convert';
import 'package:flutter/services.dart';

import 'music_model.dart';
import 'logger.dart';

/// 搜索响应，key 为音乐源名称，value 为该源的歌曲列表.
typedef SearchResponse = Map<String, List<SongInfo>>;

/// 下载结果.
class DownloadResult {
  final String status;
  final String? savePath;
  final String? error;

  const DownloadResult({
    required this.status,
    this.savePath,
    this.error,
  });

  factory DownloadResult.fromJson(Map<String, dynamic> json) {
    return DownloadResult(
      status: json['status'] as String? ?? 'error',
      savePath: json['savePath'] as String?,
      error: json['error'] as String?,
    );
  }

  bool get isOk => status == 'ok';
}

/// 批量下载结果汇总.
class BatchDownloadResult {
  final List<DownloadResult> results;
  final int okCount;
  final int totalCount;

  const BatchDownloadResult({
    required this.results,
    required this.okCount,
    required this.totalCount,
  });

  factory BatchDownloadResult.fromJson(Map<String, dynamic> json) {
    final resultsList = (json['results'] as List<dynamic>?)
            ?.map((e) => DownloadResult.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return BatchDownloadResult(
      results: resultsList,
      okCount: json['okCount'] as int? ?? 0,
      totalCount: json['totalCount'] as int? ?? 0,
    );
  }
}

/// Flutter 侧 Python (Chaquopy) 通信桥接.
class PythonBridge {
  static const _channel = MethodChannel(
    'com.zemin.music.music_downloader/python',
  );

  PythonBridge._();

  /// 根据关键词搜索歌曲.
  ///
  /// [sources] 可选，指定搜索的音乐源显示名（如 ['QQ音乐']），
  /// 不传则搜索所有已配置的源。
  /// 返回 [SearchResponse]，key 为音乐源，value 为歌曲列表.
  /// 失败时抛出 [PythonBridgeException].
  static Future<SearchResponse> search(String keyword,
      {List<String>? sources, int searchSize = 10, String quality = 'standard'}) async {
    try {
      final args = <String, dynamic>{
        'keyword': keyword,
        'searchSize': searchSize,
        'quality': quality,
      };
      if (sources != null && sources.isNotEmpty) {
        args['sources'] = sources;
      }
      final jsonStr = await _channel.invokeMethod<String>('search', args);
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Python returned empty response');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Unknown error';
        final traceback = raw['traceback'] as String?;
        final fullMsg =
            traceback != null ? '$errorMsg\n$traceback' : errorMsg;
        throw PythonBridgeException(fullMsg);
      }
      final result = <String, List<SongInfo>>{};
      for (final entry in raw.entries) {
        final list = (entry.value as List)
            .map((e) => SongInfo.fromJson(e as Map<String, dynamic>))
            .toList();
        result[entry.key] = list;
      }
      return result;
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error('搜索桥接异常', e);
      throw PythonBridgeException('Failed to search: $e');
    }
  }

  /// 下载单首歌曲.
  ///
  /// [song] 为 [SongInfo] 实例.
  /// [quality] 音质偏好，默认 'lowest'.
  /// 返回 [DownloadResult].
  static Future<DownloadResult> download(SongInfo song,
      {String quality = 'lowest'}) async {
    try {
      final songJson = json.encode(song.toJson());
      final jsonStr = await _channel.invokeMethod<String>('download', {
        'songJson': songJson,
        'quality': quality,
      });
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Empty response from download');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Download failed';
        final traceback = raw['traceback'] as String?;
        final fullMsg =
            traceback != null ? '$errorMsg\n$traceback' : errorMsg;
        throw PythonBridgeException(fullMsg);
      }
      return DownloadResult.fromJson(raw);
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error('下载桥接异常', e);
      throw PythonBridgeException('Failed to download: $e');
    }
  }

  /// 解析歌单链接（支持 QQ音乐 / 网易云音乐）.
  ///
  /// 返回 [SearchResponse]，格式与 search() 一致。
  static Future<SearchResponse> parsePlaylist(String playlistUrl) async {
    try {
      final jsonStr =
          await _channel.invokeMethod<String>('parsePlaylist', {
        'playlistUrl': playlistUrl,
      });
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Python returned empty response');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Unknown error';
        final traceback = raw['traceback'] as String?;
        final fullMsg =
            traceback != null ? '$errorMsg\n$traceback' : errorMsg;
        throw PythonBridgeException(fullMsg);
      }
      final result = <String, List<SongInfo>>{};
      for (final entry in raw.entries) {
        final list = (entry.value as List)
            .map((e) => SongInfo.fromJson(e as Map<String, dynamic>))
            .toList();
        result[entry.key] = list;
      }
      return result;
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      throw PythonBridgeException('Failed to parse playlist: $e');
    }
  }

  /// 批量下载歌曲.
  ///
  /// [songs] 为 [SongInfo] 列表.
  /// [quality] 音质偏好，默认 'lowest'.
  /// 返回 [BatchDownloadResult].
  static Future<BatchDownloadResult> batchDownload(
      List<SongInfo> songs,
      {String quality = 'lowest'}) async {
    try {
      final songsJson =
          json.encode(songs.map((s) => s.toJson()).toList());
      final jsonStr =
          await _channel.invokeMethod<String>('batchDownload', {
        'songsJson': songsJson,
        'quality': quality,
      });
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Empty response from batch download');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Download failed';
        final traceback = raw['traceback'] as String?;
        final fullMsg =
            traceback != null ? '$errorMsg\n$traceback' : errorMsg;
        throw PythonBridgeException(fullMsg);
      }
      return BatchDownloadResult.fromJson(raw);
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error('批量下载桥接异常', e);
      throw PythonBridgeException('Failed to batch download: $e');
    }
  }

  /// 获取已安装的 musicdl 版本号.
  static Future<String> getVersion() async {
    try {
      final version = await _channel.invokeMethod<String>('getVersion');
      return version ?? 'unknown';
    } catch (e) {
      throw PythonBridgeException('Failed to get version: $e');
    }
  }

  /// 设置下载目录.
  static Future<void> setDownloadDir(String dir) async {
    try {
      await _channel.invokeMethod('setDownloadDir', {'dir': dir});
    } catch (e) {
      throw PythonBridgeException('Failed to set download dir: $e');
    }
  }

  /// 获取当前下载目录.
  static Future<String> getDownloadDir() async {
    try {
      final dir = await _channel.invokeMethod<String>('getDownloadDir');
      return dir ?? '';
    } catch (e) {
      throw PythonBridgeException('Failed to get download dir: $e');
    }
  }

  /// Android 11+: 检查是否有所有文件访问权限.
  static Future<bool> hasStoragePermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasStoragePerm') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Android 11+: 跳转系统设置请求所有文件访问权限.
  static Future<void> requestStoragePermission() async {
    await _channel.invokeMethod('requestStoragePerm');
  }
}

/// PythonBridge 操作异常.
class PythonBridgeException implements Exception {
  final String message;
  const PythonBridgeException(this.message);

  @override
  String toString() => 'PythonBridgeException: $message';
}
