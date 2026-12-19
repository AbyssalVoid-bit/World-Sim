#!/usr/bin/env python3
"""Preview server for the WORLDSEED web export.

This is the single project entry point for local and Cloud previews:

    python3 dev_server.py            # serves build/web on 0.0.0.0:3000
    PORT=4100 python3 dev_server.py  # honors the host's injected port
    python3 dev_server.py --build-only
    bash start_preview.sh            # supervised and detached; auto-restarts on exit
    bun run dev                      # same as bash start_preview.sh

The server binds all interfaces because the Cloud preview edge reaches the
sandbox from another address. It serves build/web relative to this file (not
the caller's working directory), sets the MIME types Godot's web export needs,
and adds the cross-origin isolation headers. If the export is missing or older
than the game sources, the server runs the Godot Web export before listening,
so a restored workspace with build/ removed still comes up by itself.
"""
from __future__ import annotations

import argparse
import fcntl
import functools
import http.server
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent
DEFAULT_WEB_DIR = REPO_ROOT / "build" / "web"
GODOT_RELEASE = "4.8-stable"
GODOT_TEMPLATE_VERSION = "4.8.stable"
GODOT_RELEASE_URL = (
    "https://github.com/godotengine/godot/releases/download/"
    f"{GODOT_RELEASE}/Godot_v{GODOT_RELEASE}_linux.x86_64.zip"
)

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

REQUIRED_BUILD_FILES = ("index.html", "index.js", "index.wasm", "index.pck")
SOURCE_PATHS = ("project.godot", "export_presets.cfg", "scripts", "data", "scenes", "assets")
# Drop folder for new asset uploads: excluded from game exports and never a rebuild trigger.
IGNORED_SOURCE_PATHS = ("assets/new_upload",)


class GameHandler(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, path):  # noqa: D401 - stdlib signature
        ext = os.path.splitext(str(path))[1].lower()
        if ext in EXTRA_TYPES:
            return EXTRA_TYPES[ext]
        return super().guess_type(path)

    def do_GET(self):
        if self.path.split("?", 1)[0] == "/healthz":
            body = b"ok\n"
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        super().do_GET()

    def do_HEAD(self):
        if self.path.split("?", 1)[0] == "/healthz":
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.end_headers()
            return
        super().do_HEAD()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, max-age=0")
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        super().end_headers()

    def log_message(self, fmt, *args):  # keep logs compact
        sys.stderr.write("[worldseed-server] %s - %s\n" % (self.address_string(), fmt % args))


def _data_dir() -> Path:
    xdg = os.environ.get("XDG_DATA_HOME")
    base = Path(xdg) if xdg else Path.home() / ".local" / "share"
    return base / "godot" / "export_templates" / GODOT_TEMPLATE_VERSION


def _export_template_paths() -> list[Path]:
    primary = _data_dir() / "web_nothreads_release.zip"
    fallback = (
        Path.home()
        / ".local"
        / "share"
        / "godot"
        / "export_templates"
        / GODOT_TEMPLATE_VERSION
        / "web_nothreads_release.zip"
    )
    return [primary] if fallback == primary else [primary, fallback]


def find_godot() -> Path | None:
    candidates: list[str | Path | None] = [
        os.environ.get("GODOT_BIN"),
        shutil.which("godot"),
        shutil.which("godot4"),
        REPO_ROOT / ".tools" / "godot" / "Godot_v4.8-stable_linux.x86_64",
        Path("/tmp/godot/Godot_v4.8-stable_linux.x86_64"),
        Path.home() / ".local" / "bin" / "godot",
        Path("/usr/local/bin/godot"),
        Path("/usr/bin/godot"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).is_file() and os.access(candidate, os.X_OK):
            return Path(candidate)
    for path in sorted(Path("/tmp/godot").glob("Godot_v4*-stable_linux.x86_64")):
        if path.is_file() and os.access(path, os.X_OK):
            return path
    return None


def _download_godot() -> Path | None:
    """Fetch the Godot 4.8 Linux binary when no local copy exists."""
    tools_dir = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "worldseed-tools"
    binary = tools_dir / "Godot_v4.8-stable_linux.x86_64"
    if binary.is_file() and os.access(binary, os.X_OK):
        return binary
    try:
        tools_dir.mkdir(parents=True, exist_ok=True)
        archive = tools_dir / "godot.zip"
        print(f"[worldseed-server] Godot not found; downloading {GODOT_RELEASE_URL}", flush=True)
        urllib.request.urlretrieve(GODOT_RELEASE_URL, archive)
        expected_name = f"Godot_v{GODOT_RELEASE}_linux.x86_64"
        with zipfile.ZipFile(archive) as zf:
            for member in zf.namelist():
                if member.endswith("/"):
                    continue
                target = tools_dir / Path(member).name
                with zf.open(member) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst)
                if target.name == expected_name:
                    target.chmod(0o755)
                    binary = target
        archive.unlink(missing_ok=True)
        if binary.is_file() and os.access(binary, os.X_OK):
            return binary
        for candidate in tools_dir.glob("*linux.x86_64"):
            if candidate.is_file() and os.access(candidate, os.X_OK):
                return candidate
    except Exception as exc:  # noqa: BLE001 - report the real startup error
        print(f"[worldseed-server] Could not download Godot: {exc}", file=sys.stderr)
    return None


def ensure_export_templates() -> bool:
    if any(path.is_file() for path in _export_template_paths()):
        return True
    data_dir = _data_dir()
    print(
        "[worldseed-server] Godot Web export templates are missing.\n"
        f"  Install Godot {GODOT_TEMPLATE_VERSION} Web templates so that {data_dir / 'web_nothreads_release.zip'} exists,\n"
        "  or run the project on a machine that already has the export.",
        file=sys.stderr,
    )
    return False


def build_is_stale(web_dir: Path) -> bool:
    missing = [name for name in REQUIRED_BUILD_FILES if not (web_dir / name).is_file()]
    if missing:
        return True
    build_time = min((web_dir / name).stat().st_mtime for name in REQUIRED_BUILD_FILES)
    newest = 0.0
    ignored = [(REPO_ROOT / rel).resolve() for rel in IGNORED_SOURCE_PATHS]
    for rel in SOURCE_PATHS:
        path = REPO_ROOT / rel
        if path.is_file():
            newest = max(newest, path.stat().st_mtime)
        elif path.is_dir():
            for item in path.rglob("*"):
                if not item.is_file():
                    continue
                resolved = item.resolve()
                if any(resolved == ig or ig in resolved.parents for ig in ignored):
                    continue
                if item.suffix == ".import":
                    continue
                newest = max(newest, item.stat().st_mtime)
    return newest > build_time


def run_export(web_dir: Path) -> bool:
    godot = find_godot() or _download_godot()
    if godot is None:
        print(
            "[worldseed-server] Cannot build the Web export: Godot 4.8 is not installed.\n"
            "  Put Godot on PATH (or in GODOT_BIN), or restore build/web/index.html.",
            file=sys.stderr,
        )
        return False
    if not ensure_export_templates():
        return False
    web_dir.mkdir(parents=True, exist_ok=True)
    command = [
        str(godot),
        "--headless",
        "--path",
        str(REPO_ROOT),
        "--export-release",
        "Web",
        str(web_dir / "index.html"),
    ]
    print(f"[worldseed-server] Building Web export with {godot}", flush=True)
    try:
        result = subprocess.run(
            command,
            capture_output=True,
            text=True,
            timeout=240,
            cwd=str(REPO_ROOT),
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        print(f"[worldseed-server] Web export failed to start: {exc}", file=sys.stderr)
        return False
    if result.returncode != 0:
        tail = "\n".join((result.stderr or result.stdout or "").splitlines()[-20:])
        print(f"[worldseed-server] Web export failed (exit {result.returncode}):\n{tail}", file=sys.stderr)
        return False
    missing = [name for name in REQUIRED_BUILD_FILES if not (web_dir / name).is_file()]
    if missing:
        print(f"[worldseed-server] Web export finished without: {', '.join(missing)}", file=sys.stderr)
        return False
    print("[worldseed-server] Web export ready in %s" % web_dir, flush=True)
    return True


def build_with_lock(web_dir: Path, force: bool = False, allow_build: bool = True) -> bool:
    """Build when stale (or always with force), serialized across processes."""
    if not force and not build_is_stale(web_dir):
        return True
    if not allow_build:
        missing = [name for name in REQUIRED_BUILD_FILES if not (web_dir / name).is_file()]
        if missing:
            print(
                f"[worldseed-server] Web export is incomplete in {web_dir}: missing {', '.join(missing)}",
                file=sys.stderr,
            )
            return False
        return True
    lock_path = Path(tempfile.gettempdir()) / "worldseed-preview-build.lock"
    with open(lock_path, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not force and not build_is_stale(web_dir):
            return True
        return run_export(web_dir)


def main() -> int:
    parser = argparse.ArgumentParser(description="Serve the WORLDSEED web export.")
    parser.add_argument("--host", default=os.environ.get("HOST", "0.0.0.0"))
    parser.add_argument("--port", type=int, default=int(os.environ.get("PORT", "3000")))
    parser.add_argument("--dir", default=str(DEFAULT_WEB_DIR))
    parser.add_argument("--build-only", action="store_true", help="build the web export and exit")
    parser.add_argument("--no-build", action="store_true", help="serve the existing export even if sources are newer")
    args = parser.parse_args()
    root = Path(args.dir)
    if not root.is_absolute():
        root = (REPO_ROOT / root).resolve()

    if args.build_only:
        return 0 if build_with_lock(root, force=True) else 1
    if not build_with_lock(root, allow_build=not args.no_build):
        return 1

    handler = functools.partial(GameHandler, directory=str(root))
    try:
        server = http.server.ThreadingHTTPServer((args.host, args.port), handler)
    except OSError as exc:
        print(
            f"[worldseed-server] Cannot listen on {args.host}:{args.port}: {exc}",
            file=sys.stderr,
        )
        return 1
    server.daemon_threads = True
    print(
        "Serving WORLDSEED from %s at http://%s:%d/ (health: /healthz)"
        % (root, args.host, args.port),
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
