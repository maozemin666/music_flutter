# android/src/main/python/music_helper.py
"""musicdl Python helper for Android (Chaquopy integration)."""
import json
import os
import re
import traceback
from contextlib import suppress
from urllib.parse import urlparse


# Defer heavy imports to avoid module-load failures from missing deps.
_musicdl_pkg = None
MusicClient = None
SongInfo = None
IOUtils = None

# Monkey-patch fake_useragent to skip online DB fetch on Android startup.
# Without this, UserAgent() stalls for seconds trying to download the UA list.
try:
    import fake_useragent
    _orig_user_agent = fake_useragent.UserAgent
    _PATCH_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    class _FastUserAgent(_orig_user_agent):
        def __init__(self, *args, **kwargs):
            kwargs.setdefault("platforms", ["desktop"])
            kwargs.setdefault("browsers", ["chrome", "edge", "firefox"])
            kwargs.setdefault("fallback", _PATCH_UA)
            super().__init__(*args, **kwargs)
            # Override random at the class level as a property instead of instance attribute,
            # because newer fake_useragent defines random as a read-only property.
            type(self).random = property(lambda s: _PATCH_UA)
    fake_useragent.UserAgent = _FastUserAgent
except Exception:
    pass


def _ensure_imports():
    """Lazily import musicdl modules."""
    global _musicdl_pkg, MusicClient, SongInfo, IOUtils
    if MusicClient is not None:
        return
    from musicdl import musicdl as _mdl
    _musicdl_pkg = _mdl
    from musicdl.musicdl import MusicClient as _MC
    MusicClient = _MC
    from musicdl.modules.utils import SongInfo as _SI, IOUtils as _IOU
    SongInfo = _SI
    IOUtils = _IOU


# 全局客户端缓存 —— 按需初始化，只初始化实际需要的源
_CLIENT = None
_CACHED_SOURCES = frozenset()  # 当前缓存中包含哪些源
_LAST_INIT_ERROR = None

# 下载目录，由 Android 通过 set_download_dir() 设置
_DOWNLOAD_DIR = None

# ---- 常量 ----
_NIL_SET = {'NULL', 'null', 'None', 'none', ''}
_JSON_KEY_ERROR = 'error'
_JSON_KEY_STATUS = 'status'
_JSON_KEY_OK = 'ok'
_JSON_KEY_SAVE_PATH = 'savePath'
_JSON_KEY_LRC_PATH = 'lrcPath'
_JSON_KEY_TRACEBACK = 'traceback'
_JSON_KEY_SEARCH = 'search'
_JSON_KEY_DOWNLOAD = 'download'
_JSON_KEY_LYRIC = 'lyric'
_QUALITY_LOWEST = 'lowest'
_QUALITY_STANDARD = 'standard'
_QUALITY_HIGH = 'high'
_DEFAULT_EXT = 'mp3'
_SOURCE_QQ = "QQMusicClient"
_SOURCE_NETEASE = "NeteaseMusicClient"
_SOURCE_QQ_DISPLAY = "QQ音乐"
_SOURCE_NETEASE_DISPLAY = "网易云音乐"
# 源名称映射: musicdl 内部名 → 用户友好名
_SOURCE_NAME_MAP = {
    _SOURCE_QQ: _SOURCE_QQ_DISPLAY,
    _SOURCE_NETEASE: _SOURCE_NETEASE_DISPLAY,
}
# 反向映射: 用户友好名 → musicdl 内部名
_SOURCE_KEY_MAP = {v: k for k, v in _SOURCE_NAME_MAP.items()}
_DEFAULT_SOURCES = [_SOURCE_QQ, _SOURCE_NETEASE]
_TEMP_DIR_NAME = "MusicDownloader"


def set_download_dir(path):
    """Called from Android to set the download output directory."""
    global _DOWNLOAD_DIR
    _DOWNLOAD_DIR = path
    os.makedirs(_DOWNLOAD_DIR, exist_ok=True)


def _get_download_dir():
    """Get the download directory, with fallback to temp dir."""
    global _DOWNLOAD_DIR
    if _DOWNLOAD_DIR:
        return _DOWNLOAD_DIR
    import tempfile
    tmp = tempfile.gettempdir()
    _DOWNLOAD_DIR = os.path.join(tmp, "MusicDownloader", "outputs")
    os.makedirs(_DOWNLOAD_DIR, exist_ok=True)
    return _DOWNLOAD_DIR


def _get_client(source_keys=None, search_size=10):
    """按需初始化 MusicClient，仅包含指定的源。返回 None 表示失败。

    Args:
        source_keys: musicdl 内部源名列表，如 ["QQMusicClient"]。
        search_size: 每源搜索结果数量，默认 10。
    """
    global _CLIENT, _CACHED_SOURCES, _LAST_INIT_ERROR

    if not source_keys:
        return None
    source_set = frozenset(source_keys)

    # 缓存命中：源集合一致 → 复用客户端，仅更新 search_size
    if _CLIENT is not None and _CACHED_SOURCES == source_set:
        for c in _CLIENT.music_clients.values():
            c.search_size_per_source = search_size
            c.search_size_per_page = search_size
        return _CLIENT

    _ensure_imports()

    import logging
    logging.basicConfig(level=logging.INFO)

    out_dir = _get_download_dir()
    cfg = {src: {"work_dir": out_dir, "search_size_per_source": search_size} for src in source_keys}

    try:
        _CLIENT = MusicClient(
            music_sources=list(source_keys),
            init_music_clients_cfg=cfg,
        )
        _CACHED_SOURCES = source_set
        _LAST_INIT_ERROR = None
    except Exception as exc:
        _LAST_INIT_ERROR = (
            f"MusicClient init failed: {exc}\n{traceback.format_exc()}"
        )
        return None

    return _CLIENT


def _get_source_client(source_key, search_size=10):
    """获取单个源客户端（按需初始化后从 MusicClient 中取出）。"""
    client = _get_client([source_key], search_size=search_size)
    if client is None:
        return None
    return client.music_clients.get(source_key)

def _extract_ext_from_url(url):
    """从下载 URL 提取文件扩展名（兜底逻辑）。"""
    if not url or not isinstance(url, str):
        return None
    # 去掉查询参数和片段
    path = urlparse(url).path
    # 取最后一个点后面的部分
    if '.' in path:
        ext = path.rsplit('.', 1)[-1].lower()
        # 只接受合理的音频扩展名 (2-5 个字符)
        if 2 <= len(ext) <= 5 and ext.isalnum():
            return ext
    return None


def _try_parse_int(val):
    """尝试将值解析为整数，支持字符串类型（如 '12345678'）。"""
    if val is None:
        return None
    if isinstance(val, (int, float)):
        return int(val) if val > 0 else None
    if isinstance(val, str):
        try:
            return int(val)
        except (ValueError, TypeError):
            return None
    return None


def _extract_size_from_data(raw_data):
    """从原始 API 返回数据中提取文件大小（兜底逻辑）。

    音乐搜索流程中产生两类原始数据:
      - raw_data['search']: QQ音乐搜索 API 返回的歌曲元信息
      - raw_data['download']: 第三方解析 API (vkeys/xcvts等) 返回的下载信息

    QQ音乐搜索 API 不包含文件大小字段，但第三方 API 通常会返回
    size/filesize/file_size 等字段。本函数同时检查两类数据。
    """
    if not raw_data or not isinstance(raw_data, dict):
        return None

    # 候选字段名（按优先级排序，覆盖各种第三方 API 的命名习惯）
    size_keys = (
        'size', 'filesize', 'file_size', 'fileSize', 'song_size',
        'song_filesize', 'music_size',
    )

    # 第一步: 从 download 数据中提取（第三方 API 响应，最可能有 size）
    download_data = raw_data.get('download', {})
    if isinstance(download_data, dict):
        for key in size_keys:
            val = _try_parse_int(download_data.get(key))
            if val:
                return _format_bytes(val)
        # 有些 API 把 size 嵌套在 data 子对象里 (如 vkeys/xcvts)
        inner = download_data.get('data', {})
        if isinstance(inner, dict):
            for key in size_keys:
                val = _try_parse_int(inner.get(key))
                if val:
                    return _format_bytes(val)

    # 第二步: 从 search 数据中提取（兜底，虽然 QQ 音乐搜索通常没有）
    search_data = raw_data.get('search', {})
    if isinstance(search_data, dict):
        for key in ('size_flac', 'size_320', 'size_128', 'size_ogg', 'size_hq',
                    'size128', 'size320', 'sizeflac', 'sizeape', 'sizeogg'):
            val = _try_parse_int(search_data.get(key))
            if val:
                return _format_bytes(val)

    return None


def _extract_bitrate_from_data(raw_data):
    """从原始 API 数据中提取比特率（用于文件大小估算）。"""
    if not raw_data or not isinstance(raw_data, dict):
        return None

    br_keys = ('br', 'bitrate', 'bit_rate', 'bitRate', 'quality', 'rate')

    # 从 download 数据提取
    download_data = raw_data.get('download', {})
    if isinstance(download_data, dict):
        for key in br_keys:
            val = _try_parse_int(download_data.get(key))
            if val:
                return val
        inner = download_data.get('data', {})
        if isinstance(inner, dict):
            for key in br_keys:
                val = _try_parse_int(inner.get(key))
                if val:
                    return val
    return None


def _estimate_size_from_bitrate(bitrate, duration_s):
    """根据比特率(kbps)和时长(秒)估算文件大小（最后的兜底）。

    公式: size_bytes ≈ bitrate_kbps × 1000 × duration_s / 8
    """
    if not bitrate or not duration_s:
        return None
    if not isinstance(bitrate, (int, float)) or bitrate <= 0:
        return None
    if not isinstance(duration_s, (int, float)) or duration_s <= 0:
        return None
    estimated_bytes = int(bitrate * 1000 * duration_s / 8)
    if estimated_bytes <= 0:
        return None
    return _format_bytes(estimated_bytes)


def _format_bytes(size_bytes):
    """将字节数格式化为可读字符串。"""
    if size_bytes <= 0:
        return None
    if size_bytes < 1024:
        return f"{size_bytes} B"
    elif size_bytes < 1024 * 1024:
        return f"{size_bytes / 1024:.1f} KB"
    else:
        return f"{size_bytes / (1024 * 1024):.1f} MB"


def _song_to_dict(song):
    """Convert a SongInfo dataclass to a JSON-safe dict.

    在 Android 环境中，AudioLinkTester.test() 发出的 HEAD/GET 请求
    可能无法获取 Content-Length 头（CDN 使用 chunked 传输），导致
    file_size 和 file_size_bytes 为空。本函数通过多层兜底策略补全:

      1. 优先使用 SongInfo 自身的 ext / file_size / file_size_bytes
      2. ext 兜底: 从 download_url 路径提取扩展名
      3. fileSize 兜底: 从 raw_data['download']（第三方 API 响应）
         和 raw_data['search'] 中提取 size 字段
      4. fileSize 最终兜底: 根据 比特率 × 时长 估算
    """
    raw_data = getattr(song, "raw_data", {}) or {}
    raw_search = raw_data.get("search", {})
    download_url = song.download_url

    # 源名称映射
    source_name = _SOURCE_NAME_MAP.get(song.source, song.source or "")

    # ext 兜底: 如果为 None 或 "NULL"，尝试从 URL 提取
    ext = song.ext
    if not ext or ext == "NULL":
        ext = _extract_ext_from_url(download_url) or ""

    # fileSize 兜底（三层策略）
    file_size = song.file_size
    file_size_bytes = song.file_size_bytes

    if (not file_size or file_size == "NULL") and (not file_size_bytes or file_size_bytes == 0):
        # 策略1: 从 raw_data 提取（优先 download → search）
        file_size = _extract_size_from_data(raw_data)

    if (not file_size or file_size == "NULL") and (not file_size_bytes or file_size_bytes == 0):
        # 策略2: 根据比特率估算（最后兜底）
        # 优先用 song.bitrate，其次从 raw_data 提取，再次根据扩展名猜
        bitrate = song.bitrate or _extract_bitrate_from_data(raw_data)
        if not bitrate and ext:
            # 常见格式默认比特率 (kbps)
            _DEFAULT_BITRATES = {
                'flac': 900, 'ape': 900, 'wav': 1411, 'alac': 900,
                'mp3': 320, 'aac': 256, 'm4a': 256, 'ogg': 320,
                'wma': 192, 'opus': 160,
            }
            bitrate = _DEFAULT_BITRATES.get(ext.lower(), 320)
        file_size = _estimate_size_from_bitrate(bitrate, song.duration_s)

    # 如果仍然为空，设为空字符串
    if not file_size or file_size == "NULL":
        file_size = ""

    # fileSizeBytes: 如果仍为 0，也尝试从 raw_data 取
    if not file_size_bytes or file_size_bytes == 0:
        file_size_bytes = raw_search.get("size320") or raw_search.get("size_flac") or 0

    return {
        "source": source_name,
        "sourceKey": song.source or "",
        "songName": song.song_name,
        "singers": song.singers,
        "album": song.album,
        "ext": ext,
        "fileSize": file_size,
        "fileSizeBytes": file_size_bytes,
        "durationS": song.duration_s,
        "duration": song.duration,
        "bitrate": song.bitrate,
        "coverUrl": song.cover_url,
        "downloadUrl": download_url,
        "identifier": getattr(song, "identifier", None),
        "lyric": getattr(song, "lyric", None),
        # Keep raw search data for download re-parsing
        "rawSearch": raw_search,
    }


def _is_playlist_url(text):
    """检测输入是否为歌单链接（QQ音乐 / 网易云音乐）。"""
    if not text or not isinstance(text, str):
        return False
    return bool(
        re.search(r'music\.163\.com.*(?:playlist|song\?id)', text)
        or re.search(r'y\.qq\.com.*(?:playlist|songlist|disstid|songDetail)', text)
    )


def _to_py_list(java_list):
    """将 Chaquopy 传入的 Java ArrayList 转为 Python list。

    Chaquopy 从 Kotlin 传 List<T> 到 Python 时，对象是 java.util.ArrayList，
    它不支持 Python 的迭代协议（__iter__），所以 list() 会报错
    'ArrayList object is not iterable'。必须用 Java 的 .size() 和 .get(i) 手动转换。
    """
    if java_list is None:
        return None
    try:
        return list(java_list)
    except TypeError:
        return [str(java_list.get(i)) for i in range(java_list.size())]


def search(keyword, source_names=None, search_size=10, quality='lowest'):
    """搜索歌曲 / 解析歌单。返回 JSON 字符串。

    Args:
        keyword: 搜索关键词 或 歌单链接。
        source_names: 可选，音乐源显示名列表（如 ["QQ音乐"]）。
        search_size: 每源返回数量，默认 10。
        quality: 音质偏好 'lowest' | 'standard' | 'high'，默认 'lowest'。
    """
    source_names = _to_py_list(source_names)
    quality = str(quality) if quality else 'lowest'
    print(f"[music_helper] search: keyword={keyword[:30]}..., sources={source_names}, size={search_size}, quality={quality}", flush=True)

    if _is_playlist_url(keyword):
        return _do_parse_playlist(keyword)

    return _do_search(keyword, source_names, search_size, quality)


def _resolve_source_keys(source_names):
    """将用户友好名列表转为 musicdl 内部源名列表。

    默认返回 QQ音乐 + 网易云音乐 两个源。
    注意：Chaquopy 从 Kotlin 传入的 List 是 Java ArrayList，
    需要显式 list() 转换才能被 Python 迭代。
    """
    if not source_names:
        return ["QQMusicClient", "NeteaseMusicClient"]
    # list() 确保兼容 Java ArrayList（Chaquopy 传参）
    return [_SOURCE_KEY_MAP.get(str(n), str(n)) for n in list(source_names)]


def _do_search(keyword, source_names=None, search_size=10, quality='lowest'):
    """按关键词搜索歌曲。

    quality 控制 QQ 音乐音质：
      'high'     → 所有解析器（FLAC 优先）
      'standard' → 跳过 L1(svip)，用 L2+L3+L4（320k MP3/M4A）
      'lowest'   → 跳过 L1+L2，用 L3+L4（128k MP3）
    """
    try:
        _ensure_imports()
        source_keys = _resolve_source_keys(source_names)

        client = _get_client(source_keys, search_size=search_size)
        if client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or "MusicClient not initialized"},
                ensure_ascii=False,
            )

        # 低/标准音质：搜索前临时替换 QQ 客户端解析器，限制音质等级
        restored_parse = None
        restored_official = None
        if quality != _QUALITY_HIGH and "QQMusicClient" in client.music_clients:
            qq = client.music_clients["QQMusicClient"]
            restored_parse = qq._parsewiththirdpartapis
            restored_official = qq._parsewithofficialapiv1

            if quality == _QUALITY_LOWEST:
                parsers = [qq._parsewithcyapi, qq._parsewithxunhuisiapi, qq._parsewithlxmusicapi, qq._parsewithlpzapi]
            else:
                parsers = [qq._parsewithxianyuwapi, qq._parsewithnkiapi, qq._parsewithtangapi, qq._parsewith317akapi,
                          qq._parsewithcyapi, qq._parsewithxunhuisiapi, qq._parsewithlxmusicapi, qq._parsewithlpzapi]

            def restricted_parse(search_result, request_overrides=None):
                from musicdl.modules.utils import AudioLinkTester as _ALT
                for p in parsers:
                    si = SongInfo(source=qq.source, raw_data={'search': search_result, 'download': {}, 'lyric': {}})
                    with suppress(Exception): si = p(search_result, request_overrides)
                    if si.with_valid_download_url and si.ext in _ALT.VALID_AUDIO_EXTS:
                        return si
                return SongInfo(source=qq.source)
            qq._parsewiththirdpartapis = restricted_parse

            def restricted_official(search_result, song_info_flac=None, **kwargs):
                """如果第三方解析器已返回有效结果，跳过官方 API（避免返回更高音质），但仍获取歌词。"""
                if song_info_flac and song_info_flac.with_valid_download_url:
                    _supplement_lyric(qq, search_result, song_info_flac)
                    return song_info_flac
                return restored_official(search_result, song_info_flac=song_info_flac, **kwargs)
            qq._parsewithofficialapiv1 = restricted_official

        try:
            results = client.search(keyword)
        finally:
            if restored_parse:
                client.music_clients["QQMusicClient"]._parsewiththirdpartapis = restored_parse
            if restored_official:
                client.music_clients["QQMusicClient"]._parsewithofficialapiv1 = restored_official

        serialized = {
            _SOURCE_NAME_MAP.get(src, src): [_song_to_dict(s) for s in songs]
            for src, songs in results.items()
        }
        return json.dumps(serialized, ensure_ascii=False)
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def download(song_json, quality='lowest'):
    """下载单首歌曲。返回 JSON 字符串。

    策略（与 musicdl 原始逻辑对齐）：
      1. 优先使用搜索阶段已解析的 downloadUrl（搜索时已调用第三方+官方API）
      2. 若直链失效，按 quality 限制重新解析 → 下载（与搜索阶段音质一致）
      3. 下载后魔数校验，剔除 HTML / JSON / 视频
    """
    try:
        _ensure_imports()
        data = json.loads(song_json)
        song_id = data.get("identifier", "")
        search_result = data.get("rawSearch", {})
        source_key = data.get("sourceKey", "QQMusicClient")
        pre_url = data.get("downloadUrl", "")
        quality = str(quality) if quality else 'lowest'
        print(f"[music_helper] download: id={song_id}, source={source_key}, quality={quality}", flush=True)

        if not song_id:
            return json.dumps(
                {"error": "Missing song identifier for download"},
                ensure_ascii=False,
            )

        src_client = _get_source_client(source_key)
        if src_client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or f"Music client '{source_key}' not initialized"},
                ensure_ascii=False,
            )

        out_dir = _get_download_dir()
        song_info = None

        # 策略1: 使用搜索阶段已解析的直链
        if pre_url and str(pre_url).startswith("http"):
            ext = data.get("ext", "") or "mp3"
            song_info = SongInfo(
                source=source_key,
                download_url=pre_url,
                ext=ext,
                song_name=data.get("songName", "unknown"),
                singers=data.get("singers", ""),
                album=data.get("album", ""),
                identifier=song_id,
                work_dir=out_dir,
                cover_url=data.get("coverUrl"),
                lyric=data.get("lyric"),
                raw_data={"search": search_result, "download": {}, "lyric": {}},
            )
            song_info.download_url_status = {"ok": True}
            IOUtils.touchdir(out_dir)
            # 自定义文件命名: {songName}-{singers}-{album}-{identifier}.{ext}
            song_info._save_path = _build_save_path(
                out_dir, data.get("songName", ""), data.get("singers", ""),
                data.get("album", ""), song_id, ext
            )
            try:
                downloaded = src_client.download([song_info])
                # 使用 download() 返回的 SongInfo（含实际 save_path），而非重新计算
                if downloaded:
                    song_info = downloaded[0]
                    save_path = getattr(song_info, "save_path", "")
                    if save_path and os.path.exists(save_path) and _is_audio_file(save_path):
                        lrc_path = _save_lyric_file(save_path, data.get(_JSON_KEY_LYRIC))
                        result = {_JSON_KEY_STATUS: _JSON_KEY_OK, _JSON_KEY_SAVE_PATH: save_path}
                        if lrc_path: result[_JSON_KEY_LRC_PATH] = lrc_path
                        return json.dumps(result, ensure_ascii=False)
                    # 下载成功但内容非音频 → 删掉重试
                    if save_path and os.path.exists(save_path):
                        os.remove(save_path)
            except Exception:
                pass
            song_info = None  # 直链失败，走策略2

        # 策略2: 重新解析 + 下载（应用与搜索阶段一致的音质限制）
        if not search_result:
            return json.dumps(
                {"error": f"No download URL and no search data for song {song_id}"},
                ensure_ascii=False,
            )

        song_info = _reparse_with_quality(src_client, search_result, quality)

        if not song_info or not song_info.with_valid_download_url:
            return json.dumps(
                {"error": f"Failed to obtain download URL for song {song_id}"},
                ensure_ascii=False,
            )

        song_info.work_dir = out_dir
        IOUtils.touchdir(song_info.work_dir)
        # 自定义文件命名: {songName}-{singers}-{album}-{identifier}.{ext}
        song_info._save_path = _build_save_path(
            out_dir, getattr(song_info, 'song_name', ''),
            getattr(song_info, 'singers', ''),
            getattr(song_info, 'album', ''),
            getattr(song_info, 'identifier', ''),
            getattr(song_info, 'ext', 'mp3')
        )
        src_client.download([song_info])
        save_path = getattr(song_info, "save_path", "")

        # 魔数校验
        if save_path and os.path.exists(save_path):
            if not _is_audio_file(save_path):
                os.remove(save_path)
                return json.dumps(
                    {"error": "Downloaded content is not valid audio"},
                    ensure_ascii=False,
                )

        lrc_path = _save_lyric_file(save_path, getattr(song_info, 'lyric', ''))
        result = {_JSON_KEY_STATUS: _JSON_KEY_OK, _JSON_KEY_SAVE_PATH: save_path}
        if lrc_path: result[_JSON_KEY_LRC_PATH] = lrc_path
        return json.dumps(result, ensure_ascii=False)
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def _build_save_path(work_dir, song_name, singers, album, identifier, ext):
    """构建下载文件保存路径: {songName}-{singers}-{album}-{identifier}.{ext}

    示例: /downloads/青花瓷-周杰伦-我很忙-002qU5aY3Qu24y.m4a
    """
    _NIL = _NIL_SET
    parts = []
    for v in (song_name, singers, album, identifier):
        s = str(v).strip() if v else ''
        if s and s not in _NIL:
            parts.append(s)
    base = '-'.join(parts) if parts else 'unknown'
    ext_clean = str(ext).removeprefix('.') if ext else 'mp3'
    return os.path.join(str(work_dir), f"{base}.{ext_clean}")


def _save_lyric_file(audio_path, lyric_text):
    """保存歌词为同名 .lrc 文件，返回路径或 None。"""
    _NIL = {'NULL', 'null', 'None', 'none', ''}
    if not lyric_text or str(lyric_text).strip() in _NIL:
        return None
    lrc_path = os.path.splitext(audio_path)[0] + '.lrc'
    try:
        with open(lrc_path, 'w', encoding='utf-8') as f:
            f.write(str(lyric_text))
        return lrc_path
    except Exception:
        return None


def _supplement_lyric(src_client, search_result, song_info):
    """根据音乐源类型从对应官方歌词 API 获取歌词，补充到 SongInfo 中。

    与各源 _parsewithofficialapiv1 的歌词补充逻辑一致：
      - QQ音乐:     c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg
      - 网易云音乐:  interface3.music.163.com/api/song/lyric
    """
    source = getattr(src_client, 'source', '')

    # 如果已有有效歌词（非 None/NULL），跳过
    current = getattr(song_info, 'lyric', None)
    if current and str(current) not in _NIL_SET:
        return

    try:
        import base64 as _b64
        from musicdl.modules.utils import resp2json as _r2j, cleanlrc as _clrc, safeextractfromdict as _sfd

        if source == 'QQMusicClient':
            song_id = search_result.get('mid') or search_result.get('songmid')
            if not song_id:
                return
            params = {'songmid': str(song_id), 'g_tk': '5381', 'loginUin': '0',
                      'hostUin': '0', 'format': 'json', 'inCharset': 'utf8',
                      'outCharset': 'utf-8', 'platform': 'yqq'}
            resp = src_client.get(
                'https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg',
                headers={'Referer': 'https://y.qq.com/portal/player.html'},
                params=params,
            )
            resp.raise_for_status()
            lyric_result = _r2j(resp)
            lyric = _clrc(_b64.b64decode(lyric_result.get('lyric') or b'').decode('utf-8'))

        elif source == 'NeteaseMusicClient':
            song_id = search_result.get('id')
            if not song_id:
                return
            data = {'id': song_id, 'cp': 'false', 'tv': '0', 'lv': '0',
                    'rv': '0', 'kv': '0', 'yv': '0', 'ytv': '0', 'yrv': '0'}
            resp = src_client.post(
                'https://interface3.music.163.com/api/song/lyric',
                data=data,
            )
            resp.raise_for_status()
            lyric_result = _r2j(resp)
            lyric = _clrc(_sfd(lyric_result, ['lrc', 'lyric'], '') or '')
        else:
            return

        if lyric and lyric not in _NIL_SET:
            song_info.lyric = lyric
            song_info.raw_data['lyric'] = lyric_result
    except Exception:
        pass


def _reparse_with_quality(src_client, search_result, quality):
    """按音质偏好重新解析下载链接。

    与 _do_search 中的 restricted_parse / restricted_official 逻辑一致：
      - 'high':     所有解析器（L1+L2+L3+L4），FLAC 优先
      - 'standard':  L2+L3+L4（320k MP3/M4A 为主）
      - 'lowest':    L3+L4（128k MP3）

    参照原始 musicdl qq.py _search 流程：
      song_info_flac = _parsewiththirdpartapis(...)  → 第三方 API
      song_info = _parsewithofficialapiv1(..., song_info_flac=flac)  → 官方 API 比较
      final = song_info if valid else song_info_flac
    """
    from musicdl.modules.utils import AudioLinkTester as _ALT

    source_key = src_client.source

    if quality == 'high' or source_key != 'QQMusicClient':
        # 高音质 / 非QQ源: 使用原始解析器，走完整 _search 流程
        song_info_flac = src_client._parsewiththirdpartapis(search_result=search_result)
        if song_info_flac and song_info_flac.with_valid_download_url and song_info_flac.ext in _ALT.VALID_AUDIO_EXTS:
            song_info = song_info_flac
            with suppress(Exception):
                si = src_client._parsewithofficialapiv1(
                    search_result=search_result, song_info_flac=song_info_flac
                )
                if si and si.with_valid_download_url:
                    song_info = si
        else:
            song_info = src_client._parsewithofficialapiv1(search_result=search_result)
        return song_info if (song_info and song_info.with_valid_download_url) else None

    # standard / lowest: 限制解析器层级
    if quality == _QUALITY_LOWEST:
        parsers = [
            src_client._parsewithcyapi, src_client._parsewithxunhuisiapi,
            src_client._parsewithlxmusicapi, src_client._parsewithlpzapi
        ]
    else:  # standard
        parsers = [
            src_client._parsewithxianyuwapi, src_client._parsewithnkiapi,
            src_client._parsewithtangapi, src_client._parsewith317akapi,
            src_client._parsewithcyapi, src_client._parsewithxunhuisiapi,
            src_client._parsewithlxmusicapi, src_client._parsewithlpzapi
        ]

    # 用受限解析器解析（等同于 restricted_parse）
    song_info_flac = SongInfo(source=source_key, raw_data={'search': search_result, 'download': {}, 'lyric': {}})
    for p in parsers:
        with suppress(Exception):
            si = p(search_result)
            if si.with_valid_download_url and si.ext in _ALT.VALID_AUDIO_EXTS:
                song_info_flac = si
                break

    # 官方 API 比较（等同于 restricted_official：若受限解析已有有效结果，跳过官方 API 但仍补充歌词）
    if song_info_flac.with_valid_download_url and song_info_flac.ext in _ALT.VALID_AUDIO_EXTS:
        _supplement_lyric(src_client, search_result, song_info_flac)
        return song_info_flac

    # 受限解析失败，走官方 API（传入 song_info_flac 做大小比较）
    with suppress(Exception):
        si = src_client._parsewithofficialapiv1(
            search_result=search_result, song_info_flac=song_info_flac
        )
        if si and si.with_valid_download_url:
            return si

    return None


def _is_audio_file(filepath):
    """简单校验：文件存在、非空、非 HTML/JSON。

    通过文件头检测假文件（HTML 错误页 / JSON 响应），不做大小限制。
    """
    if not os.path.exists(filepath):
        return False
    try:
        if os.path.getsize(filepath) == 0:
            return False
        with open(filepath, 'rb') as f:
            header = f.read(16)
        if header[:4].lower() in (b'<htm', b'<!do', b'<?xm'):
            return False
        if header[:1] in (b'{', b'['):
            return False
        return True
    except Exception:
        return True


def parse_playlist(playlist_url):
    """解析歌单链接（QQ/网易云），返回 JSON。

    返回格式与 search() 一致: {source_name: [song_dict, ...]}
    自动检测链接对应的源，只初始化该源。
    """
    return _do_parse_playlist(playlist_url)


def _do_parse_playlist(playlist_url):
    """内部实现：解析歌单，只初始化匹配的源。"""
    try:
        _ensure_imports()

        # 根据链接域名判断源，只初始化该源
        if '163.com' in playlist_url:
            source_keys = ["NeteaseMusicClient"]
        elif 'qq.com' in playlist_url:
            source_keys = ["QQMusicClient"]
        else:
            # 兜底：两个源都试
            source_keys = ["QQMusicClient", "NeteaseMusicClient"]

        client = _get_client(source_keys)
        if client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or "MusicClient not initialized"},
                ensure_ascii=False,
            )
        song_infos = client.parseplaylist(playlist_url)
        if not song_infos:
            return json.dumps(
                {"error": f"No songs found in playlist: {playlist_url}"},
                ensure_ascii=False,
            )
        grouped = {}
        for si in song_infos:
            source_name = _SOURCE_NAME_MAP.get(si.source, si.source or "")
            grouped.setdefault(source_name, []).append(_song_to_dict(si))
        return json.dumps(grouped, ensure_ascii=False)
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def batch_download(songs_json, quality='lowest'):
    """Download multiple songs. songs_json is a JSON array of song dicts.

    Returns JSON with per-song results.
    """
    try:
        _ensure_imports()
        songs = json.loads(songs_json)
        if not isinstance(songs, list):
            songs = [songs]
        print(f"[music_helper] batch_download: count={len(songs)}, quality={quality}", flush=True)

        results = []
        for song_data in songs:
            song_json = json.dumps(song_data, ensure_ascii=False)
            result_str = download(song_json, quality=quality)
            result = json.loads(result_str)
            result["songName"] = song_data.get("songName", "")
            results.append(result)

        ok_count = sum(1 for r in results if r.get("status") == "ok")
        return json.dumps(
            {"results": results, "okCount": ok_count, "totalCount": len(results)},
            ensure_ascii=False,
        )
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def get_version():
    """Return the musicdl package version."""
    try:
        _ensure_imports()
        return _musicdl_pkg.__version__
    except Exception as exc:
        return f"error: {exc}"
