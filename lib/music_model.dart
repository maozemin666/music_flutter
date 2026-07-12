/// 统一的歌曲信息数据模型，与 Python musicdl SongInfo 字段对应。
///
/// 这是 Flutter 端的唯一歌曲数据模型，同时用于：
///   - Python ↔ Flutter 桥接（MethodChannel JSON 序列化）
///   - UI 层展示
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
      source: json['source']?.toString(),
      sourceKey: json['sourceKey']?.toString(),
      songName: json['songName']?.toString() ?? '',
      singers: json['singers']?.toString() ?? '',
      album: json['album']?.toString(),
      duration: json['duration']?.toString(),
      durationS: (json['durationS'] as num?)?.toInt(),
      ext: json['ext']?.toString(),
      fileSize: json['fileSize']?.toString(),
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      coverUrl: json['coverUrl']?.toString(),
      downloadUrl: json['downloadUrl']?.toString(),
      bitrate: (json['bitrate'] as num?)?.toInt(),
      identifier: json['identifier']?.toString(),
      lyric: json['lyric']?.toString(),
      rawSearch: json['rawSearch'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
    'source': source,
    'sourceKey': sourceKey,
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
    'lyric': lyric,
    'rawSearch': rawSearch,
  };

  /// 格式化后的标题行，如 "歌名 - 歌手"
  String get displayTitle => '$songName - $singers';

  /// 判断某个字符串字段是否有效（非null、非空、非"NULL"）
  static bool isValid(String? value) {
    return value != null &&
        value.isNotEmpty &&
        value != 'NULL' &&
        value != 'null';
  }
}
