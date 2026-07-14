import 'package:flutter/material.dart';

/// 应用全局常量
class AppConstants {
  AppConstants._();

  // ---- 通道 ----
  static const channelName = 'com.zemin.music.music_downloader/python';

  // ---- 音乐源 ----
  static const sourceQQ = 'QQ音乐';
  static const sourceNetease = '网易云音乐';
  static const allSources = [sourceQQ, sourceNetease];

  // ---- 音质 ----
  static const qualityLowest = 'lowest';
  static const qualityStandard = 'standard';
  static const qualityHigh = 'high';
  static const defaultQuality = qualityLowest;

  // ---- SharedPreferences Key ----
  static const prefsKeySources = 'selected_sources';
  static const prefsKeySize = 'search_size';
  static const prefsKeyDir = 'download_dir';
  static const prefsKeyQuality = 'audio_quality';
  static const prefsKeyHistory = 'search_history';

  // ---- 搜索 ----
  static const defaultSearchSize = 10;
  static const searchSizeOptions = [5, 10, 15, 20, 50, 100];
  static const maxHistoryCount = 5;

  // ---- 下载 ----
  static const defaultAppVersion = '1.0.0';
  static const fallbackVersion = 'unknown';

  // ---- 应用 ----
  static const appTitle = '音乐下载器';
  static const seedColor = Color(0xFF1565C0);
  static const appBarFontSize = 20.0;
  static const snackBarRadius = 8.0;

  // ---- 日志 ----
  static const logTag = 'APP';
  static const logLevelError = 1000;
  static const logLevelWarning = 900;
  static const logLevelInfo = 800;

  // ---- SongInfo JSON 字段 ----
  static const songJsonSource = 'source';
  static const songJsonSourceKey = 'sourceKey';
  static const songJsonSongName = 'songName';
  static const songJsonSingers = 'singers';
  static const songJsonAlbum = 'album';
  static const songJsonDuration = 'duration';
  static const songJsonDurationS = 'durationS';
  static const songJsonExt = 'ext';
  static const songJsonFileSize = 'fileSize';
  static const songJsonFileSizeBytes = 'fileSizeBytes';
  static const songJsonCoverUrl = 'coverUrl';
  static const songJsonDownloadUrl = 'downloadUrl';
  static const songJsonBitrate = 'bitrate';
  static const songJsonIdentifier = 'identifier';
  static const songJsonLyric = 'lyric';
  static const songJsonRawSearch = 'rawSearch';

  // ---- Sentinel / NIL ----
  static const sentinelNullUpper = 'NULL';
  static const sentinelNullLower = 'null';
  static const sentinelNone = 'None';
  static const nilValues = {
    sentinelNullUpper,
    sentinelNullLower,
    sentinelNone,
    'none',
    '',
  };

  // ---- JSON 字段 ----
  static const jsonStatus = 'status';
  static const jsonOk = 'ok';
  static const jsonError = 'error';
  static const jsonSavePath = 'savePath';
  static const jsonLrcPath = 'lrcPath';
  static const jsonTraceback = 'traceback';
  static const jsonResults = 'results';
  static const jsonOkCount = 'okCount';
  static const jsonTotalCount = 'totalCount';
  static const jsonSongName = 'songName';

  // ---- 目录 ----
  static const cacheDirName = 'M-Music';
  static const defaultTargetDirName = 'M-Music';

  // ---- UI 颜色 ----
  static const Color colorWhite = Colors.white;
  static const Color colorBlue = Colors.blue;

  static Color get colorGrey100 => Colors.grey.shade100;

  static Color get colorGrey200 => Colors.grey.shade200;

  static Color get colorGrey300 => Colors.grey.shade300;

  static Color get colorGrey400 => Colors.grey.shade400;

  static Color get colorGrey500 => Colors.grey.shade500;

  static Color get colorGrey50 => Colors.grey.shade50;

  static Color get colorBlue50 => Colors.blue.shade50;

  static Color get colorBlue100 => Colors.blue.shade100;

  static Color get colorBlue200 => Colors.blue.shade200;

  static Color get colorBlue300 => Colors.blue.shade300;

  static Color get colorBlue400 => Colors.blue.shade400;

  static Color get colorBlue700 => Colors.blue.shade700;

  static Color get colorBlue900 => Colors.blue.shade900;

  static Color get colorRed300 => Colors.red.shade300;
  static const Color colorRed = Colors.red;
  static const Color colorGreen = Colors.green;
  static const Color colorOrange = Colors.orange;
  static const Color colorBlack87 = Colors.black87;
  static const Color colorTransparent = Colors.transparent;

  // ---- UI 文本样式 ----
  static const TextStyle textMeta = TextStyle(fontSize: 12, color: Colors.grey);
  static const TextStyle textHint = TextStyle(fontSize: 13, color: Colors.grey);
  static const TextStyle textLabel = TextStyle(fontSize: 15);
  static const TextStyle textSectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle textDropdown = TextStyle(
    fontSize: 15,
    color: Colors.black87,
    fontWeight: FontWeight.w500,
  );
  static const TextStyle textChipSelected = TextStyle(color: Colors.blue);
  static const TextStyle textSongTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.black87,
  );

  // ---- UI 文本字符串 ----
  static const labelSettings = '设置';
  static const labelCancel = '取消';
  static const labelRetry = '重试';
  static const labelBrowse = '浏览';
  static const labelSelectAll = '全选';
  static const labelDeselectAll = '取消全选';
  static const labelClearHistory = '清空历史';
  static const labelDownload = '下载';
  static const labelMultiDownload = '多选下载';
  static const labelMultiDownloadHint = '进入多选模式';
  static const labelUnknown = '未知';
  static const labelDownloadQuality = '下载音质';
  static const labelPerSource = '每源显示';
  static const labelLowQuality = '低音质';
  static const labelStandardQuality = '标准音质';
  static const labelHighQuality = '高音质';
  static const hintSearch = '关键词或歌单链接';
  static const hintSourceSelect = '选择启用的音乐源（至少选一个）';
  static const hintEmptySearch = '输入关键词或歌单链接搜索';
  static const sectionMusicSource = '音乐源';
  static const sectionQuality = '音质偏好';
  static const sectionSearchSize = '搜索数量';
  static const sectionDownloadDir = '下载目录';

  // ---- UI 文本（动态模板）----
  static const searchingText = '搜索中...';
  static const searchNowText = '立即搜索';
  static const searchingDialog = '正在搜索...';
  static const downloadingDialog = '正在下载...';
  static const downloadingText = '下载中...';
  static const downloadSelected = '下载选中';
  static const searchFailed = '搜索失败';

  static String sizeOption(int n) => '$n 条';

  static String downloadingCount(int n) => '正在下载 $n 首...';

  static String selectedCount(int n) => '已选 $n 首';

  static String downloadComplete(String? path) => '下载完成: ${path ?? ""}';

  static String downloadFailed(String? err) => '下载失败: ${err ?? "未知错误"}';

  static String downloadException(dynamic e) => '下载异常: $e';

  static String batchSuccess(int ok, int total) => '下载完成！成功 $ok/$total 首';

  static String batchPartial(int ok, int failed) =>
      '下载完成：成功 $ok 首，失败 $failed 首';

  static String batchException(dynamic e) => '批量下载异常: $e';
  static const singerLabel = '歌手: ';
  static const albumLabel = '专辑: ';

  static String settingsFailed(String msg) => '设置失败: $msg';

  // ---- 日志文本 ----
  static const logSearchFailed = '搜索失败';
  static const logSearchError = '搜索异常';
  static const logSearchBridgeError = '搜索桥接异常';
  static const logDownloadError = '下载异常';
  static const logDownloadBridgeError = '下载桥接异常';
  static const logBatchDownloadError = '批量下载异常';
  static const logBatchDownloadBridgeError = '批量下载桥接异常';
  static const logSetDirFailed = '设置下载目录失败';
  static const logLoadDirFailed = '加载下载目录失败';
  static const logDirNotWritable = '目录不可写';

  // ---- UI 尺寸 ----
  static const double paddingPage = 16;
  static const double paddingCard = 16;
  static const double paddingHorizontal = 12;
  static const double spacingXS = 4;
  static const double spacingS = 6;
  static const double spacingM = 8;
  static const double spacingL = 10;
  static const double spacingXL = 12;
  static const double spacingXXL = 16;
  static const double spacingSection = 24;
  static const double radiusCard = 12;
  static const double radiusChip = 30;
  static const double radiusBtn = 20;
  static const double radiusCover = 6;
  static const double coverSize = 48;
  static const double iconSizeSmall = 16;
  static const double iconSizeNormal = 18;
  static const double iconSizeMedium = 20;
  static const double iconSizeLarge = 24;
  static const double loadingIndicatorSize = 36;
  static const double loadingIndicatorSmall = 18;
  static const double chipHeight = 32;

  // ---- 超时 ----
  static const durationDelay = Duration(milliseconds: 50);
  static const durationSnackBar = Duration(seconds: 2);
  static const durationSnackBarLong = Duration(seconds: 3);

  // ---- 播放器 ----
  static const labelPlay = '播放';
  static const playerTitle = '音乐播放器';
  static const labelLyrics = '歌词';
  static const labelNoLyrics = '暂无歌词';
  static const double playerCoverSize = 200;
  static const double playerControlSize = 48;
  static const double playerControlSizeSmall = 36;
  static const double playerBtnRadius = 28;
  static const double playerPadding = 24;
  static const double lyricsFontSize = 15;
  static const double lyricsActiveFontSize = 17;
  static const double lyricsLineHeight = 36;
  static const Color lyricsActiveColor = Color(0xFF1565C0);
  static const labelSequential = '顺序播放';
  static const labelRepeatOne = '单曲循环';
  static const labelShuffle = '随机播放';
}
