#!/usr/bin/env python3
"""Small local web server for the WORLDSEED web export.

Usage: python3 dev_server.py [--port 3000] [--dir build/web]

Serves the exported game with correct MIME types for .wasm and .pck files,
sends no-cache headers so a fresh export is picked up immediately, and adds
cross-origin isolation headers (safe for the no-threads build too).
"""
from __future__ import annotations

import argparse
import functools
import http.server
import os
import sys

EXTRA_TYPES = {
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".js": "text/javascript; charset=utf-8",
    ".mjs": "text/javascript; charset=utf-8",
    ".json": "application/json; charset=utf-8",
    ".html": "text/html; charset=utf-8",
    ".css": "text/css; charset=utf-8",
    ".svg": "image/svg+xml",
    ".png": "image/png",
    ".webmanifest": "application/manifest+json",
}


class GameHandler(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, path):  # noqa: D401 - stdlib signature
        ext = os.path.splitext(str(path))[1].lower()
        if ext in EXTRA_TYPES:
            return EXTRA_TYPES[ext]
        return super().guess_type(path)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, max-age=0")
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        super().end_headers()

    def log_message(self, fmt, *args):  # keep logs compact
        sys.stderr.write("[worldseed-server] %s - %s\n" % (self.address_string(), fmt % args))


def main() -> int:
    parser = argparse.ArgumentParser(description="Serve the WORLDSEED web export.")
    parser.add_argument("--port", type=int, default=int(os.environ.get("PORT", "3000")))
    parser.add_argument("--dir", default="build/web")
    args = parser.parse_args()
    root = os.path.abspath(args.dir)
    if not os.path.isfile(os.path.join(root, "index.html")):
        print("No web export found in %s. Run: godot --headless --path . --export-release Web build/web/index.html" % root, file=sys.stderr)
        return 1
    handler = functools.partial(GameHandler, directory=root)
    server = http.server.ThreadingHTTPServer(("0.0.0.0", args.port), handler)
    print("Serving WORLDSEED from %s at http://localhost:%d/" % (root, args.port), flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
