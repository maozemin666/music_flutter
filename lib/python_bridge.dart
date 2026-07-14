/// 封装 Flutter MethodChannel，提供与 Android Python (Chaquopy + musicdl) 通信的接口.

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'constants.dart';
import 'music_model.dart';
import 'logger.dart';

typedef SearchResponse = Map<String, List<SongInfo>>;

class DownloadResult {
  final String status;
  final String? savePath;
  final String? error;

  const DownloadResult({required this.status, this.savePath, this.error});

  factory DownloadResult.fromJson(Map<String, dynamic> json) {
    return DownloadResult(
      status:
          json[AppConstants.jsonStatus] as String? ?? AppConstants.jsonError,
      savePath: json[AppConstants.jsonSavePath] as String?,
      error: json[AppConstants.jsonError] as String?,
    );
  }

  bool get isOk => status == AppConstants.jsonOk;
}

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
    final resultsList =
        (json[AppConstants.jsonResults] as List<dynamic>?)
            ?.map((e) => DownloadResult.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return BatchDownloadResult(
      results: resultsList,
      okCount: json[AppConstants.jsonOkCount] as int? ?? 0,
      totalCount: json[AppConstants.jsonTotalCount] as int? ?? 0,
    );
  }
}

class PythonBridge {
  static const _channel = MethodChannel(AppConstants.channelName);

  PythonBridge._();

  static String _parseError(Map<String, dynamic> raw, String fallback) {
    final msg = raw[AppConstants.jsonError] as String? ?? fallback;
    final tb = raw[AppConstants.jsonTraceback] as String?;
    return tb != null ? '$msg\n$tb' : msg;
  }

  static Future<SearchResponse> search(
    String keyword, {
    List<String>? sources,
    int searchSize = AppConstants.defaultSearchSize,
    String quality = AppConstants.defaultQuality,
  }) async {
    try {
      final args = <String, dynamic>{
        'keyword': keyword,
        'searchSize': searchSize,
        'quality': quality,
      };
      if (sources != null && sources.isNotEmpty) args['sources'] = sources;
      final jsonStr = await _channel.invokeMethod<String>('search', args);
      if (jsonStr == null || jsonStr.isEmpty)
        throw PythonBridgeException('Python returned empty response');
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError))
        throw PythonBridgeException(_parseError(raw, 'Unknown error'));
      final result = <String, List<SongInfo>>{};
      for (final entry in raw.entries) {
        result[entry.key] = (entry.value as List)
            .map((e) => SongInfo.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return result;
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error(AppConstants.logSearchBridgeError, e);
      throw PythonBridgeException('Failed to search: $e');
    }
  }

  static Future<DownloadResult> download(
    SongInfo song, {
    String quality = AppConstants.defaultQuality,
  }) async {
    try {
      final songJson = json.encode(song.toJson());
      final jsonStr = await _channel.invokeMethod<String>('download', {
        'songJson': songJson,
        'quality': quality,
      });
      if (jsonStr == null || jsonStr.isEmpty)
        throw PythonBridgeException('Empty response from download');
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError))
        throw PythonBridgeException(_parseError(raw, 'Download failed'));
      return DownloadResult.fromJson(raw);
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error(AppConstants.logDownloadBridgeError, e);
      throw PythonBridgeException('Failed to download: $e');
    }
  }

  static Future<SearchResponse> parsePlaylist(String playlistUrl) async {
    try {
      final jsonStr = await _channel.invokeMethod<String>('parsePlaylist', {
        'playlistUrl': playlistUrl,
      });
      if (jsonStr == null || jsonStr.isEmpty)
        throw PythonBridgeException('Python returned empty response');
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError))
        throw PythonBridgeException(_parseError(raw, 'Unknown error'));
      final result = <String, List<SongInfo>>{};
      for (final entry in raw.entries) {
        result[entry.key] = (entry.value as List)
            .map((e) => SongInfo.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return result;
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      throw PythonBridgeException('Failed to parse playlist: $e');
    }
  }

  static Future<BatchDownloadResult> batchDownload(
    List<SongInfo> songs, {
    String quality = AppConstants.defaultQuality,
  }) async {
    try {
      final songsJson = json.encode(songs.map((s) => s.toJson()).toList());
      final jsonStr = await _channel.invokeMethod<String>('batchDownload', {
        'songsJson': songsJson,
        'quality': quality,
      });
      if (jsonStr == null || jsonStr.isEmpty)
        throw PythonBridgeException('Empty response from batch download');
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError))
        throw PythonBridgeException(_parseError(raw, 'Download failed'));
      return BatchDownloadResult.fromJson(raw);
    } on PythonBridgeException {
      rethrow;
    } catch (e) {
      AppLogger.error(AppConstants.logBatchDownloadBridgeError, e);
      throw PythonBridgeException('Failed to batch download: $e');
    }
  }

  static Future<String> getVersion() async {
    try {
      return await _channel.invokeMethod<String>('getVersion') ??
          AppConstants.fallbackVersion;
    } catch (e) {
      throw PythonBridgeException('Failed to get version: $e');
    }
  }

  static Future<String> getAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return AppConstants.defaultAppVersion;
    }
  }

  static Future<void> setDownloadDir(String dir) async {
    try {
      await _channel.invokeMethod('setDownloadDir', {'dir': dir});
    } catch (e) {
      throw PythonBridgeException('Failed to set download dir: $e');
    }
  }

  static Future<String> getDownloadDir() async {
    try {
      return await _channel.invokeMethod<String>('getDownloadDir') ?? '';
    } catch (e) {
      throw PythonBridgeException('Failed to get download dir: $e');
    }
  }
}

class PythonBridgeException implements Exception {
  final String message;

  const PythonBridgeException(this.message);

  @override
  String toString() => 'PythonBridgeException: $message';
}
