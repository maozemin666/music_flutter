/// 封装 Flutter MethodChannel，提供与 Android Python (Chaquopy + musicdl) 通信的接口.
///
/// Channel: `com.zemin.music.music_downloader/python`
/// 方法: `search`, `download`, `getVersion`

import 'dart:convert';
import 'package:flutter/services.dart';

/// 来自 musicdl SongInfo 的搜索结果数据模型.
class SongResult {
  final String? source;
  final String? songName;
  final String? singers;
  final String? album;
  final String? duration;
  final int? durationS;
  final String? ext;
  final String? fileSize;
  final int? fileSizeBytes;
  final String? coverUrl;
  final String? downloadUrl;
  final int? bitrate;
  final String? identifier;
  final Map<String, dynamic>? rawSearch;

  const SongResult({
    this.source,
    this.songName,
    this.singers,
    this.album,
    this.duration,
    this.durationS,
    this.ext,
    this.fileSize,
    this.fileSizeBytes,
    this.coverUrl,
    this.downloadUrl,
    this.bitrate,
    this.identifier,
    this.rawSearch,
  });

  factory SongResult.fromJson(Map<String, dynamic> json) {
    return SongResult(
      source: json['source'] as String?,
      songName: json['songName'] as String?,
      singers: json['singers'] as String?,
      album: json['album'] as String?,
      duration: json['duration'] as String?,
      durationS: json['durationS'] as int?,
      ext: json['ext'] as String?,
      fileSize: json['fileSize'] as String?,
      fileSizeBytes: json['fileSizeBytes'] as int?,
      coverUrl: json['coverUrl'] as String?,
      downloadUrl: json['downloadUrl'] as String?,
      bitrate: json['bitrate'] as int?,
      identifier: json['identifier'] as String?,
      rawSearch: json['rawSearch'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        'songName': songName,
        'singers': singers,
        'album': album,
        'duration': duration,
        'durationS': durationS,
        'ext': ext,
        'fileSize': fileSize,
        'fileSizeBytes': fileSizeBytes,
        'coverUrl': coverUrl,
        'downloadUrl': downloadUrl,
        'bitrate': bitrate,
        'identifier': identifier,
        'rawSearch': rawSearch,
      };
}

/// 搜索响应，key 为音乐源名称，value 为该源的歌曲列表.
typedef SearchResponse = Map<String, List<SongResult>>;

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

/// Flutter 侧 Python (Chaquopy) 通信桥接.
class PythonBridge {
  static const _channel = MethodChannel(
    'com.zemin.music.music_downloader/python',
  );

  PythonBridge._();

  /// 根据关键词搜索歌曲.
  ///
  /// 返回 [SearchResponse]，key 为音乐源，value 为歌曲列表.
  /// 失败时抛出 [PythonBridgeException].
  static Future<SearchResponse> search(String keyword) async {
    try {
      final jsonStr = await _channel.invokeMethod<String>('search', {
        'keyword': keyword,
      });
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Python returned empty response');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Unknown error';
        final traceback = raw['traceback'] as String?;
        final fullMsg = traceback != null
            ? '$errorMsg\n$traceback'
            : errorMsg;
        print(fullMsg);
        throw PythonBridgeException(fullMsg);
      }
      final result = <String, List<SongResult>>{};
      for (final entry in raw.entries) {
        final list = (entry.value as List)
            .map((e) => SongResult.fromJson(e as Map<String, dynamic>))
            .toList();
        result[entry.key] = list;
      }
      return result;
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      throw PythonBridgeException('Failed to search: $e');
    }
  }

  /// 下载歌曲.
  ///
  /// [songJson] 为 [SongResult] 的 JSON 格式.
  /// 返回 [DownloadResult].
  static Future<DownloadResult> download(SongResult song) async {
    try {
      final songJson = json.encode(song.toJson());
      final jsonStr = await _channel.invokeMethod<String>('download', {
        'songJson': songJson,
      });
      if (jsonStr == null || jsonStr.isEmpty) {
        throw PythonBridgeException('Empty response from download');
      }
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey('error')) {
        final errorMsg = raw['error'] as String? ?? 'Download failed';
        final traceback = raw['traceback'] as String?;
        final fullMsg = traceback != null
            ? '$errorMsg\n$traceback'
            : errorMsg;
        throw PythonBridgeException(fullMsg);
      }
      return DownloadResult.fromJson(raw);
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      throw PythonBridgeException('Failed to download: $e');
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
}

/// PythonBridge 操作异常.
class PythonBridgeException implements Exception {
  final String message;
  const PythonBridgeException(this.message);

  @override
  String toString() => 'PythonBridgeException: $message';
}
