"""main.py - Serious Python entry point.

Runs in the background, watching for JSON request files from the Flutter
app and writing JSON response files back. Communication protocol:

  Flutter writes:  {MUSIC_DL_DATA_DIR}/requests/req_{id}.json
  Python responds: {MUSIC_DL_DATA_DIR}/responses/resp_{id}.json

The data directory is passed via MUSIC_DL_DATA_DIR env var from Flutter.
"""
import json
import os
import sys
import time
import traceback

# ---- Path setup ----
# On Android (serious_python), __file__ is not defined — the app dir is
# already on sys.path, so this is a no-op in that case.
try:
    _APP_DIR = os.path.dirname(os.path.abspath(__file__))
    if _APP_DIR not in sys.path:
        sys.path.insert(0, _APP_DIR)
except NameError:
    pass

# ---- Constants ----
# Use the data directory passed from Flutter, fallback to cwd/data
_DATA_DIR = os.environ.get("MUSIC_DL_DATA_DIR", os.path.join(os.getcwd(), "data"))
_REQUESTS_DIR = os.path.join(_DATA_DIR, "requests")
_RESPONSES_DIR = os.path.join(_DATA_DIR, "responses")
_POLL_INTERVAL = 0.1  # seconds

os.makedirs(_REQUESTS_DIR, exist_ok=True)
os.makedirs(_RESPONSES_DIR, exist_ok=True)

# ---- Lazy imports ----
_music_helper = None


def _log(msg: str) -> None:
    """Print a timestamped log message to stdout (captured by serious_python)."""
    print(f"[music_helper] {msg}", flush=True)


def _get_helper():
    global _music_helper
    if _music_helper is None:
        _log("importing music_helper...")
        import music_helper as _mh
        _mh.set_download_dir(os.path.join(os.getcwd(), "downloads"))
        _music_helper = _mh
        _log("music_helper loaded")
    return _music_helper


# ---- Request dispatch ----
_DISPATCH = {
    "search": lambda args: _get_helper().search(**args),
    "download": lambda args: _get_helper().download(**args),
    "parse_playlist": lambda args: _get_helper().parse_playlist(**args),
    "batch_download": lambda args: _get_helper().batch_download(**args),
    "get_version": lambda args: _get_helper().get_version(),
    "set_download_dir": lambda args: _get_helper().set_download_dir(**args),
    "get_download_dir": lambda args: _get_helper()._get_download_dir(),
}


def _process_request(req_path: str) -> None:
    """Read a request file, execute the method, and write the response."""
    req_id = os.path.basename(req_path)[4:-5]  # req_{id}.json -> id
    resp_path = os.path.join(_RESPONSES_DIR, f"resp_{req_id}.json")

    try:
        with open(req_path, "r", encoding="utf-8") as f:
            req = json.load(f)
        os.remove(req_path)

        method = req.get("method", "")
        args = req.get("args", {})
        _log(f"processing {method} ({req_id})")

        handler = _DISPATCH.get(method)
        if handler is None:
            result = json.dumps({"error": f"Unknown method: {method}"}, ensure_ascii=False)
        else:
            result = handler(args)
            if not isinstance(result, str):
                result = json.dumps(result, ensure_ascii=False)
        _log(f"{method} done ({req_id})")
    except Exception as exc:
        _log(f"{method} FAILED ({req_id}): {exc}")
        result = json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )

    with open(resp_path, "w", encoding="utf-8") as f:
        f.write(result)


def main() -> None:
    """Main event loop: poll for request files and process them."""
    _log(f"server started, data_dir={_DATA_DIR}, cwd={os.getcwd()}")
    while True:
        try:
            req_files = sorted(
                f for f in os.listdir(_REQUESTS_DIR)
                if f.startswith("req_") and f.endswith(".json")
            )
            for req_file in req_files:
                _process_request(os.path.join(_REQUESTS_DIR, req_file))
        except Exception as exc:
            _log(f"main loop error: {exc}")
        time.sleep(_POLL_INTERVAL)


if __name__ == "__main__":
    main()
