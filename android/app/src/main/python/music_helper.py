# android/src/main/python/music_helper.py
"""musicdl Python helper for Android (Chaquopy integration)."""
import json
import os
import traceback


# Defer heavy imports to avoid module-load failures from missing deps.
_musicdl_pkg = None
MusicClient = None
SongInfo = None

def _ensure_imports():
    """Lazily import musicdl modules."""
    global _musicdl_pkg, MusicClient, SongInfo
    if MusicClient is not None:
        return
    from musicdl import musicdl as _mdl
    _musicdl_pkg = _mdl
    from musicdl.musicdl import MusicClient as _MC
    MusicClient = _MC
    from musicdl.modules.utils import SongInfo as _SI
    SongInfo = _SI


# Global client cache -- init once, reuse across calls
_CLIENT = None
_LAST_INIT_ERROR = None
_DEFAULT_SOURCES = [
    "QQMusicClient",
]


def _get_client():
    """Lazily create and cache the MusicClient. Returns None on failure."""
    global _CLIENT, _LAST_INIT_ERROR
    if _CLIENT is not None:
        return _CLIENT

    _ensure_imports()

    import tempfile
    import logging
    logging.basicConfig(level=logging.INFO)

    tmp = tempfile.gettempdir()
    out_dir = os.path.join(tmp, "MusicDownloader", "outputs")
    os.makedirs(out_dir, exist_ok=True)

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
    """Download a single song from a JSON string. Returns JSON string."""
    try:
        _ensure_imports()
        data = json.loads(song_json)
        song = SongInfo(
            source=data.get("source"),
            song_name=data.get("songName", ""),
            singers=str(data.get("singers", "")),
            album=data.get("album", ""),
            duration=data.get("duration", ""),
            duration_s=data.get("durationS", 0),
            ext=data.get("ext", ""),
            file_size=data.get("fileSize", ""),
            file_size_bytes=data.get("fileSizeBytes", 0),
            cover_url=data.get("coverUrl"),
            download_url=data.get("downloadUrl", ""),
            bitrate=data.get("bitrate", 0),
            identifier=data.get("identifier"),
        )
        client = _get_client()
        if client is None:
            return json.dumps(
                {"error": _LAST_INIT_ERROR or "MusicClient not initialized"},
                ensure_ascii=False,
            )
        client.download([song])
        return json.dumps(
            {"status": "ok", "savePath": getattr(song, "save_path", "")},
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
