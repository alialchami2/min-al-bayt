import argparse
import functools
import json
import os
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path, PurePosixPath
from urllib.parse import unquote, urlsplit


parser = argparse.ArgumentParser()
parser.add_argument("release", type=Path)
options = parser.parse_args()
root = options.release.resolve(strict=True)
manifest = json.loads((root / "precache_manifest.json").read_text(encoding="utf-8"))
paths = {unquote(urlsplit(entry["url"]).path) for entry in manifest["entries"]}
paths.update({"index.html", "precache_manifest.json", "flutter_service_worker.js"})

for name in paths:
    parts = PurePosixPath(name).parts
    path = (root / name).resolve(strict=True)
    if (
        not path.is_relative_to(root)
        or not path.is_file()
        or any(part.startswith(".") for part in parts)
        or path.suffix.lower() in {".env", ".key", ".map", ".pem", ".pfx", ".yaml", ".yml"}
    ):
        raise ValueError(f"Unexpected release asset: {name}")

allowed = {f"/{name}" for name in paths} | {"/"}


class ReleaseHandler(SimpleHTTPRequestHandler):
    def send_head(self):
        if unquote(urlsplit(self.path).path) not in allowed:
            self.send_error(404)
            return None
        return super().send_head()

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()

    def log_request(self, code="-", size="-"):
        pass


handler = functools.partial(ReleaseHandler, directory=str(root))
with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
    print(f"http://127.0.0.1:{server.server_port} PID {os.getpid()}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
