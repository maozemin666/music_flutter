/// 歌曲信息模型，与 musicdl 的 SongInfo 对应.
class Song {
  final Map<String, dynamic>? rawSearch;
  final String name;
  final String artist;
  final String duration;
  final String? source;
  final String? album;
  final String? ext;
  final String? fileSize;
  final int? fileSizeBytes;
  final int? durationS;
  final String? coverUrl;
  final String? downloadUrl;
  final int? bitrate;
  final String? identifier;

  const Song({
    this.rawSearch,
    required this.name,
    required this.artist,
    required this.duration,
    this.source,
    this.album,
    this.ext,
    this.fileSize,
    this.fileSizeBytes,
    this.durationS,
    this.coverUrl,
    this.downloadUrl,
    this.bitrate,
    this.identifier,
  });

  /// 从 python_bridge 的 SongResult 创建 UI 模型.
  factory Song.fromSongResult(Map<String, dynamic> json) {
    return Song(
      name: (json['songName'] as String?) ?? '',
      artist: (json['singers'] as String?) ?? '',
      duration: (json['duration'] as String?) ?? '',
      source: json['source'] as String?,
      album: json['album'] as String?,
      ext: json['ext'] as String?,
      fileSize: json['fileSize'] as String?,
      fileSizeBytes: json['fileSizeBytes'] as int?,
      durationS: json['durationS'] as int?,
      coverUrl: json['coverUrl'] as String?,
      downloadUrl: json['downloadUrl'] as String?,
      bitrate: json['bitrate'] as int?,
      identifier: json['identifier'] as String?,
      rawSearch: json['rawSearch'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        'songName': name,
        'singers': artist,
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