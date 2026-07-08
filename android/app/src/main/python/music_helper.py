# android/src/main/python/music_helper.py
"musicdl Python helper for Android (Chaquopy integration)."
import json
import traceback
from musicdl import musicdl
from musicdl.musicdl import MusicClient


# Global client cache -- init once, reuse across calls
_CLIENT = None
_DEFAULT_SOURCES = [
    "QQMusicClient",
]


def _get_client():
    global _CLIENT
    if _CLIENT is None:
        import os
        from pathlib import Path
        home_dir = str(Path.home())
        out_dir = os.path.join(home_dir, 'MusicDownloader', 'outputs')
        os.makedirs(out_dir, exist_ok=True)
        cfg = {}
        for src in _DEFAULT_SOURCES:
            cfg[src] = {'work_dir': out_dir}
        _CLIENT = MusicClient(
            music_sources=_DEFAULT_SOURCES,
            init_music_clients_cfg=cfg,
            clients_threadings={},
            requests_overrides={},
            search_rules={},
        )


def search(keyword):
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


def download(song_json):
    try:
        data = json.loads(song_json)
        from musicdl.modules.utils import SongInfo
        song = SongInfo(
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
        client = _get_client()
        client.download([song])
        return json.dumps({"status": "ok", "savePath": song.save_path}, ensure_ascii=False)
    except Exception as exc:
        return json.dumps({"error": str(exc), "traceback": traceback.format_exc()}, ensure_ascii=False)


def get_version():
    return musicdl.__version__
