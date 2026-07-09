# android/src/main/python/music_helper.py
"""musicdl Python helper for Android (Chaquopy integration)."""
import json
import os
import traceback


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


# Global client cache -- init once, reuse across calls
_CLIENT = None
_LAST_INIT_ERROR = None
_DEFAULT_SOURCES = [
    "QQMusicClient",
]

# Download directory, set by Android via set_download_dir().
# Falls back to temp dir if not explicitly set.
_DOWNLOAD_DIR = None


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


def _get_client():
    """Lazily create and cache the MusicClient. Returns None on failure."""
    global _CLIENT, _LAST_INIT_ERROR
    if _CLIENT is not None:
        return _CLIENT

    _ensure_imports()

    import logging
    logging.basicConfig(level=logging.INFO)

    out_dir = _get_download_dir()

    cfg = {src: {"work_dir": out_dir} for src in _DEFAULT_SOURCES}

    try:
        _CLIENT = MusicClient(
            music_sources=_DEFAULT_SOURCES,
            init_music_clients_cfg=cfg,
        )
    except Exception as exc:
        _LAST_INIT_ERROR = (
            f"MusicClient init failed: {exc}\n{traceback.format_exc()}"
        )
        return None

    return _CLIENT


def _song_to_dict(song):
    """Convert a SongInfo dataclass to a JSON-safe dict."""
    return {
        "source": song.source,
        "songName": song.song_name,
        "singers": song.singers,
        "album": song.album,
        "ext": song.ext,
        "fileSize": song.file_size,
        "fileSizeBytes": song.file_size_bytes,
        "durationS": song.duration_s,
        "duration": song.duration,
        "bitrate": song.bitrate,
        "coverUrl": song.cover_url,
        "downloadUrl": song.download_url,
        "identifier": getattr(song, "identifier", None),
        # Keep raw search data for download re-parsing
        "rawSearch": getattr(song, "raw_data", {}).get("search", {}),
    }


def search(keyword):
    """Search for songs by keyword. Returns JSON string."""
    try:
        _ensure_imports()
        client = _get_client()
        if client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or "MusicClient not initialized"},
                ensure_ascii=False,
            )
        results = client.search(keyword)
        serialized = {
            src: [_song_to_dict(s) for s in songs]
            for src, songs in results.items()
        }
        return json.dumps(serialized, ensure_ascii=False)
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def download(song_json):
    """Download a single song from a JSON string. Returns JSON string.
    
    The search results have empty download_url (simplified _search).
    This function re-parses the song info via QQ source to get a real download URL
    before downloading.
    """
    try:
        _ensure_imports()
        data = json.loads(song_json)
        song_id = data.get("identifier", "")
        search_result = data.get("rawSearch", {})

        if not song_id or not search_result:
            return json.dumps(
                {"error": "Missing song identifier or search data for download"},
                ensure_ascii=False,
            )

        client = _get_client()
        if client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or "MusicClient not initialized"},
                ensure_ascii=False,
            )

        qq_client = client.music_clients.get("QQMusicClient")
        if qq_client is None:
            return json.dumps(
                {"error": "QQMusicClient not found"},
                ensure_ascii=False,
            )

        # Parse real download URL
        song_info = qq_client._parsewithofficialapiv1(search_result=search_result)
        if not song_info or not song_info.with_valid_download_url:
            song_info = qq_client._parsewiththirdpartapis(search_result=search_result)

        if not song_info or not song_info.with_valid_download_url:
            return json.dumps(
                {"error": f"Failed to obtain download URL for song {song_id}"},
                ensure_ascii=False,
            )

        song_info.work_dir = _get_download_dir()
        IOUtils.touchdir(song_info.work_dir)
        qq_client.download([song_info])
        return json.dumps(
            {"status": "ok", "savePath": getattr(song_info, "save_path", "")},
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
