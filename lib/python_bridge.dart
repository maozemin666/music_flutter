/// Python Bridge — communicates with the embedded Python runtime
/// via file-based JSON IPC (Serious Python).
///
/// Protocol:
///   Flutter writes:  {dataDir}/requests/req_{id}.json
///   Python responds: {dataDir}/responses/resp_{id}.json
///
/// The Python entry point is `main.py` in the app bundle, which runs
/// a polling loop watching for request files.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'constants.dart';
import 'logger.dart';
import 'music_model.dart';

typedef SearchResponse = Map<String, List<SongInfo>>;

// ---- IPC Constants ----
const _kPollInterval = Duration(milliseconds: 50);
const _kRequestDir = 'requests';
const _kResponseDir = 'responses';
const _kReqPrefix = 'req_';
const _kRespPrefix = 'resp_';
const _kJsonExt = '.json';

// ---- Data Models ----

class DownloadResult {
  final String status;
  final String? savePath;
  final String? error;

  const DownloadResult({required this.status, this.savePath, this.error});

  factory DownloadResult.fromJson(Map<String, dynamic> json) {
    return DownloadResult(
      status: json[AppConstants.jsonStatus] as String? ?? AppConstants.jsonError,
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
    final resultsList = (json[AppConstants.jsonResults] as List<dynamic>?)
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

// ---- PythonBridge ----

class PythonBridge {
  PythonBridge._();

  static String? _dataDir;

  /// Must be called once before any other methods.
  /// Returns the data directory path so it can be passed to Python.
  static Future<String> initialize() async {
    final appDir = await getApplicationDocumentsDirectory();
    _dataDir = '${appDir.path}/data';
    final reqDir = Directory('$_dataDir/$_kRequestDir');
    final respDir = Directory('$_dataDir/$_kResponseDir');
    if (!await reqDir.exists()) await reqDir.create(recursive: true);
    if (!await respDir.exists()) await respDir.create(recursive: true);
    AppLogger.info('Bridge IPC dir: $_dataDir');
    return _dataDir!;
  }

  static String get _dataDirOrThrow {
    if (_dataDir == null) {
      throw StateError('PythonBridge not initialized. Call initialize() first.');
    }
    return _dataDir!;
  }

  // ---- IPC core ----

  /// Send a request to the Python runtime and wait for the response.
  static Future<String> _sendRequest(
    String method,
    Map<String, dynamic> args,
  ) async {
    final dataDir = _dataDirOrThrow;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final reqPath = '$dataDir/$_kRequestDir/$_kReqPrefix$id$_kJsonExt';
    final respPath = '$dataDir/$_kResponseDir/$_kRespPrefix$id$_kJsonExt';

    // Write request
    final reqFile = File(reqPath);
    await reqFile.writeAsString(json.encode({
      'method': method,
      'args': args,
    }));
    AppLogger.info('IPC -> $method ($id)');

    // Poll for response (no timeout — search/download are slow)
    final sw = Stopwatch()..start();
    while (true) {
      final respFile = File(respPath);
      if (await respFile.exists()) {
        final raw = await respFile.readAsString();
        await respFile.delete();
        AppLogger.info('IPC <- $method ($id) ${sw.elapsedMilliseconds}ms');
        return raw;
      }
      await Future.delayed(_kPollInterval);
    }
  }

  static String _parseError(Map<String, dynamic> raw, String fallback) {
    final msg = raw[AppConstants.jsonError] as String? ?? fallback;
    final tb = raw[AppConstants.jsonTraceback] as String?;
    return tb != null ? '$msg\n$tb' : msg;
  }

  // ---- Public API ----

  static Future<SearchResponse> search(
    String keyword, {
    List<String>? sources,
    int searchSize = AppConstants.defaultSearchSize,
    String quality = AppConstants.defaultQuality,
  }) async {
    try {
      final args = <String, dynamic>{
        'keyword': keyword,
        'search_size': searchSize,
        'quality': quality,
      };
      if (sources != null && sources.isNotEmpty) {
        args['source_names'] = sources;
      }
      final jsonStr = await _sendRequest('search', args);
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError)) {
        throw PythonBridgeException(
          _parseError(raw, AppConstants.bridgeErrUnknown),
        );
      }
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
      final jsonStr = await _sendRequest('download', {
        'song_json': songJson,
        'quality': quality,
      });
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError)) {
        throw PythonBridgeException(
          _parseError(raw, AppConstants.bridgeErrDownloadFailed),
        );
      }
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
      final jsonStr = await _sendRequest('parse_playlist', {
        'playlist_url': playlistUrl,
      });
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError)) {
        throw PythonBridgeException(
          _parseError(raw, AppConstants.bridgeErrUnknown),
        );
      }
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
      final jsonStr = await _sendRequest('batch_download', {
        'songs_json': songsJson,
        'quality': quality,
      });
      final raw = json.decode(jsonStr) as Map<String, dynamic>;
      if (raw.containsKey(AppConstants.jsonError)) {
        throw PythonBridgeException(
          _parseError(raw, AppConstants.bridgeErrDownloadFailed),
        );
      }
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
      final jsonStr = await _sendRequest('get_version', {});
      // get_version returns a plain string, not JSON object
      final decoded = json.decode(jsonStr);
      if (decoded is Map && decoded.containsKey(AppConstants.jsonError)) {
        return AppConstants.fallbackVersion;
      }
      return decoded.toString();
    } catch (e) {
      throw PythonBridgeException('Failed to get version: $e');
    }
  }

  static Future<String> getAppVersion() async {
    // App version comes from package info, not Python
    try {
      return AppConstants.defaultAppVersion;
    } catch (e) {
      return AppConstants.defaultAppVersion;
    }
  }

  static Future<void> setDownloadDir(String dir) async {
    try {
      await _sendRequest('set_download_dir', {'path': dir});
    } catch (e) {
      throw PythonBridgeException('Failed to set download dir: $e');
    }
  }

  static Future<String> getDownloadDir() async {
    try {
      final jsonStr = await _sendRequest('get_download_dir', {});
      final decoded = json.decode(jsonStr);
      if (decoded is Map && decoded.containsKey(AppConstants.jsonError)) {
        return '';
      }
      return decoded.toString();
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
