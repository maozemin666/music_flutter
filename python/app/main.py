"""main.py - Serious Python entry point.

Runs in the background, watching for JSON request files from the Flutter
app and writing JSON response files back. Communication protocol:

  Flutter writes:  data/requests/req_{id}.json
  Python responds: data/responses/resp_{id}.json

Request format: {"method": "...", "args": {...}}
Response format: {"status": "ok"/"error", ...}
"""
import json
import os
import sys
import time
import traceback

# ---- Path setup ----
_APP_DIR = os.path.dirname(os.path.abspath(__file__))
if _APP_DIR not in sys.path:
    sys.path.insert(0, _APP_DIR)

# ---- Constants ----
_DATA_DIR = os.path.join(os.getcwd(), "data")
_REQUESTS_DIR = os.path.join(_DATA_DIR, "requests")
_RESPONSES_DIR = os.path.join(_DATA_DIR, "responses")
_POLL_INTERVAL = 0.1  # seconds

os.makedirs(_REQUESTS_DIR, exist_ok=True)
os.makedirs(_RESPONSES_DIR, exist_ok=True)

# ---- Lazy imports ----
_music_helper = None


def _get_helper():
    global _music_helper
    if _music_helper is None:
        import music_helper as _mh
        _mh.set_download_dir(os.path.join(os.getcwd(), "downloads"))
        _music_helper = _mh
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

        handler = _DISPATCH.get(method)
        if handler is None:
            result = json.dumps({"error": f"Unknown method: {method}"}, ensure_ascii=False)
        else:
            result = handler(args)
            # Ensure result is a string (some handlers return JSON strings)
            if not isinstance(result, str):
                result = json.dumps(result, ensure_ascii=False)
    except Exception as exc:
        result = json.dumps(
            {"error": str(exc), "traceback": traceback.format_exc()},
            ensure_ascii=False,
        )

    with open(resp_path, "w", encoding="utf-8") as f:
        f.write(result)


def main() -> None:
    """Main event loop: poll for request files and process them."""
    print("music_helper server started", flush=True)
    while True:
        try:
            req_files = sorted(
                f for f in os.listdir(_REQUESTS_DIR)
                if f.startswith("req_") and f.endswith(".json")
            )
            for req_file in req_files:
                _process_request(os.path.join(_REQUESTS_DIR, req_file))
        except Exception as exc:
            print(f"Error in main loop: {exc}", flush=True)
        time.sleep(_POLL_INTERVAL)


if __name__ == "__main__":
    main()
