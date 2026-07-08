# android/src/main/python/music_helper.py
"""musicdl Python helper for Android (Chaquopy integration)."""
import json
import traceback
from musicdl import musicdl
from musicdl.musicdl import MusicClient


# ---------------------------------------------------------------------------
# Global client cache -- init once, reuse across calls
# ---------------------------------------------------------------------------
_CLIENT = None
_DEFAULT_SOURCES = [
    "NeteaseMusicClient",
    "QQMusicClient",
]


def _get_client():
    """Lazy-init and return the shared MusicClient instance."""
    global _CLIENT
    if _CLIENT is None:
        _CLIENT = MusicClient(
            music_sources=_DEFAULT_SOURCES,
            init_music_clients_cfg={},
            clients_threadings={},
            requests_overrides={},
            search_rules={},
        )
    return _CLIENT


def _song_to_dict(song):
    """Convert a SongInfo dataclass to a JSON-serializable dict."""
    return {
        "source": song.source,
        "songName": song.song_name,
        "singers": song.singers,
        "album": song.album,
        "duration": song.duration,
        "durationS": song.duration_s,
        "ext": song.ext,
        "fileSize": song.file_size,
        "fileSizeBytes": song.file_size_bytes,
        "coverUrl": song.cover_url,
        "downloadUrl": str(song.download_url) if song.download_url else None,
        "bitrate": song.bitrate,
        "identifier": song.identifier,
    }


def search(keyword: str) -> str:
    """Search songs by keyword.

    Returns a JSON string::
        {"source": [song_dict, ...], ...}  on success
        {"error": "...", "traceback": "..."}         on failure
    """
    try:
        client = _get_client()
        results = client.search(keyword)
        serialized = {}
        for source_name, songs in results.items():
            serialized[source_name] = [_song_to_dict(s) for s in songs]
        return json.dumps(serialized, ensure_ascii=False)
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def download(song_json: str) -> str:
    """Download a song from its JSON description.

    The JSON should match the schema produced by ``search()``.
    Returns ``{"status": "ok", "savePath": "..."}`` or
    ``{"error": "...", "traceback": "..."}``.
    """
    try:
        data = json.loads(song_json)
        song = _dict_to_song(data)
        client = _get_client()
        client.download([song])
        return json.dumps(
            {"status": "ok", "savePath": song.save_path}, ensure_ascii=False
        )
    except Exception as exc:
        return json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )


def _dict_to_song(data: dict):
    """Reconstruct a SongInfo from a dict (inverse of _song_to_dict)."""
    from musicdl.modules.utils import SongInfo

    return SongInfo(
        source=data.get("source"),
        song_name=data.get("songName"),
        singers=data.get("singers"),
        album=data.get("album"),
        duration=data.get("duration"),
        duration_s=data.get("durationS"),
        ext=data.get("ext"),
        file_size=data.get("fileSize"),
        file_size_bytes=data.get("fileSizeBytes"),
        cover_url=data.get("coverUrl"),
        download_url=data.get("downloadUrl"),
        bitrate=data.get("bitrate"),
        identifier=data.get("identifier"),
    )


def get_version() -> str:
    """Return the installed musicdl version."""
    return musicdl.__version__
