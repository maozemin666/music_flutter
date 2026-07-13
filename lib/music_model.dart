import 'constants.dart';

/// 统一的歌曲信息数据模型，与 Python musicdl SongInfo 字段对应。
class SongInfo {
  final String? source;
  final String? sourceKey;
  final String songName;
  final String singers;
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
  final String? lyric;
  final Map<String, dynamic>? rawSearch;

  const SongInfo({
    this.source,
    this.sourceKey,
    required this.songName,
    required this.singers,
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
    this.lyric,
    this.rawSearch,
  });

  factory SongInfo.fromJson(Map<String, dynamic> json) {
    return SongInfo(
      source: json[AppConstants.songJsonSource]?.toString(),
      sourceKey: json[AppConstants.songJsonSourceKey]?.toString(),
      songName: json[AppConstants.songJsonSongName]?.toString() ?? '',
      singers: json[AppConstants.songJsonSingers]?.toString() ?? '',
      album: json[AppConstants.songJsonAlbum]?.toString(),
      duration: json[AppConstants.songJsonDuration]?.toString(),
      durationS: (json[AppConstants.songJsonDurationS] as num?)?.toInt(),
      ext: json[AppConstants.songJsonExt]?.toString(),
      fileSize: json[AppConstants.songJsonFileSize]?.toString(),
      fileSizeBytes: (json[AppConstants.songJsonFileSizeBytes] as num?)
          ?.toInt(),
      coverUrl: json[AppConstants.songJsonCoverUrl]?.toString(),
      downloadUrl: json[AppConstants.songJsonDownloadUrl]?.toString(),
      bitrate: (json[AppConstants.songJsonBitrate] as num?)?.toInt(),
      identifier: json[AppConstants.songJsonIdentifier]?.toString(),
      lyric: json[AppConstants.songJsonLyric]?.toString(),
      rawSearch: json[AppConstants.songJsonRawSearch] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
    AppConstants.songJsonSource: source,
    AppConstants.songJsonSourceKey: sourceKey,
    AppConstants.songJsonSongName: songName,
    AppConstants.songJsonSingers: singers,
    AppConstants.songJsonAlbum: album,
    AppConstants.songJsonDuration: duration,
    AppConstants.songJsonDurationS: durationS,
    AppConstants.songJsonExt: ext,
    AppConstants.songJsonFileSize: fileSize,
    AppConstants.songJsonFileSizeBytes: fileSizeBytes,
    AppConstants.songJsonCoverUrl: coverUrl,
    AppConstants.songJsonDownloadUrl: downloadUrl,
    AppConstants.songJsonBitrate: bitrate,
    AppConstants.songJsonIdentifier: identifier,
    AppConstants.songJsonLyric: lyric,
    AppConstants.songJsonRawSearch: rawSearch,
  };

  String get displayTitle => '$songName - $singers';

  static bool isValid(String? value) {
    return value != null &&
        value.isNotEmpty &&
        value != AppConstants.sentinelNullUpper &&
        value != AppConstants.sentinelNullLower;
  }
}
