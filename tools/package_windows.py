#!/usr/bin/env python3
"""Build Worldseed-Windows-x64.zip from this repository.

The ZIP is self-contained: Worldseed.exe has the game data embedded, and the
launcher, readme, user guide and licenses sit beside it.

Usage:
    python3 tools/package_windows.py                export, package, write SHA-256
    python3 tools/package_windows.py --no-export    package the existing exe

Needs Godot 4.8 and the Windows release export template
(windows_release_x86_64.exe in the 4.8.stable export_templates folder,
installed by Godot's "Manage Export Templates", or fetched from
https://github.com/godotengine/godot/releases/tag/4.8-stable).
Set GODOT_BIN to the Godot 4.8 editor binary if it is not found automatically.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / "build" / "windows" / "Worldseed.exe"
ZIP_PATH = ROOT / "Worldseed-Windows-x64.zip"
SHA_PATH = ROOT / "Worldseed-Windows-x64.zip.sha256"
GODOT_VERSION = "4.8.stable"
EMBED_MAGIC = 0x43504447  # "GDPC" little-endian

# (source path in the repository, name inside the ZIP)
RELEASE_FILES = [
    (ROOT / "release" / "README.txt", "README.txt"),
    (ROOT / "release" / "Play Worldseed.bat", "Play Worldseed.bat"),
    (ROOT / "release" / "GODOT_LICENSE.txt", "GODOT_LICENSE.txt"),
    (ROOT / "docs" / "USER_GUIDE.md", "USER-GUIDE.md"),
    (ROOT / "LICENSE", "LICENSE.txt"),
    (ROOT / "assets" / "fonts" / "OFL-CormorantGaramond.txt", "OFL-CormorantGaramond.txt"),
    (ROOT / "assets" / "fonts" / "OFL-Manrope.txt", "OFL-Manrope.txt"),
]


def project_version() -> str:
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    match = re.search(r'^config/version="([^"]+)"', text, re.MULTILINE)
    if match is None:
        sys.exit("project.godot has no config/version entry.")
    return match.group(1)


def validate_release_sources(version: str) -> None:
    """Fail before building if the release files disagree with project.godot."""
    presets = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    for key in ("application/file_version", "application/product_version"):
        needle = '%s="%s.0"' % (key, version)
        if needle not in presets:
            sys.exit("export_presets.cfg is missing %s for version %s." % (needle, version))
    if 'application/icon="res://assets/icons/icon.ico"' not in presets:
        sys.exit("export_presets.cfg Windows preset does not use assets/icons/icon.ico.")
    if not (ROOT / "assets" / "icons" / "icon.ico").is_file():
        sys.exit("assets/icons/icon.ico is missing.")
    readme = (ROOT / "release" / "README.txt").read_text(encoding="utf-8")
    if ("WORLDSEED %s" % version) not in readme or ("Version %s" % version) not in readme:
        sys.exit("release/README.txt does not name version %s." % version)
    for src, arcname in RELEASE_FILES:
        if not src.is_file():
            sys.exit("Release file is missing: %s (%s)" % (src.relative_to(ROOT), arcname))


def _template_dirs() -> list[Path]:
    home = Path.home()
    dirs: list[Path] = []
    xdg = os.environ.get("XDG_DATA_HOME")
    if xdg:
        dirs.append(Path(xdg) / "godot" / "export_templates" / GODOT_VERSION)
    dirs.append(home / ".local" / "share" / "godot" / "export_templates" / GODOT_VERSION)
    appdata = os.environ.get("APPDATA")
    if appdata:
        dirs.append(Path(appdata) / "Godot" / "export_templates" / GODOT_VERSION)
    dirs.append(home / "Library" / "Application Support" / "Godot" / "export_templates" / GODOT_VERSION)
    return dirs


def find_template() -> Path | None:
    for d in _template_dirs():
        p = d / "windows_release_x86_64.exe"
        if p.is_file():
            version_file = d / "version.txt"
            if version_file.is_file() and version_file.read_text(encoding="utf-8").strip() != GODOT_VERSION:
                sys.exit(
                    "Windows export template in %s is not for Godot %s (version.txt says %r)."
                    % (d, GODOT_VERSION, version_file.read_text(encoding="utf-8").strip())
                )
            return p
    return None


def find_godot() -> str | None:
    for env in ("GODOT_BIN", "GODOT"):
        val = os.environ.get(env)
        if val and Path(val).is_file():
            return val
    cache = Path.home() / ".cache" / "worldseed-tools" / "Godot_v4.8-stable_linux.x86_64"
    if cache.is_file():
        return str(cache)
    for name in ("godot", "godot4", "Godot"):
        found = shutil.which(name)
        if found:
            return found
    return None


def validate_exe() -> None:
    """Check the PE header and the embedded PCK footer before packaging."""
    if not EXE.is_file():
        sys.exit("Missing %s; export the game first." % EXE.relative_to(ROOT))
    total = EXE.stat().st_size
    if total < 4096:
        sys.exit("Worldseed.exe is too small to be a game build.")
    with open(EXE, "rb") as fh:
        head = fh.read(0x40)
        if head[:2] != b"MZ":
            sys.exit("Worldseed.exe has no MZ header.")
        pe_off = struct.unpack_from("<I", head, 0x3C)[0]
        fh.seek(pe_off)
        if fh.read(4) != b"PE\x00\x00":
            sys.exit("Worldseed.exe has no PE header.")
        fh.seek(total - 12)
        pck_size, magic = struct.unpack("<QI", fh.read(12))
        if magic != EMBED_MAGIC or pck_size < 500_000:
            sys.exit("Worldseed.exe does not end with an embedded PCK footer.")
        start = total - 12 - pck_size
        if start < 0x40:
            sys.exit("Worldseed.exe embedded PCK offset is invalid.")
        fh.seek(start)
        if fh.read(4) != b"GDPC":
            sys.exit("Worldseed.exe embedded PCK has no GDPC header.")
    print("Checked Worldseed.exe: PE header and %d-byte embedded PCK are present." % pck_size)


def run_export(godot: str) -> None:
    EXE.parent.mkdir(parents=True, exist_ok=True)
    if EXE.exists():
        EXE.unlink()
    cmd = [godot, "--headless", "--path", str(ROOT), "--export-release", "Windows Desktop", str(EXE)]
    print("Exporting:", " ".join(cmd))
    res = subprocess.run(cmd, cwd=str(ROOT))
    if res.returncode != 0 or not EXE.is_file():
        sys.exit("Windows export failed with exit code %d" % res.returncode)


def build_zip() -> None:
    missing = [str(src.relative_to(ROOT)) for src, _ in RELEASE_FILES if not src.is_file()]
    if missing:
        sys.exit("Cannot package; missing files:\n  " + "\n  ".join(missing))
    entries = [(EXE, "Worldseed.exe")] + RELEASE_FILES
    with tempfile.NamedTemporaryFile(dir=str(ROOT), prefix=".worldseed-zip-", suffix=".tmp", delete=False) as tmp:
        tmp_path = Path(tmp.name)
    try:
        with zipfile.ZipFile(tmp_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            for src, arcname in entries:
                info = zipfile.ZipInfo.from_file(src, arcname)
                info.compress_type = zipfile.ZIP_DEFLATED
                if arcname.lower().endswith((".exe", ".bat")):
                    info.external_attr = 0o755 << 16
                with open(src, "rb") as fh, zf.open(info, "w", force_zip64=False) as out:
                    shutil.copyfileobj(fh, out, length=4 * 1024 * 1024)
        os.chmod(tmp_path, 0o644)
        os.replace(tmp_path, ZIP_PATH)
    finally:
        if tmp_path.exists():
            tmp_path.unlink()
    digest = hashlib.sha256(ZIP_PATH.read_bytes()).hexdigest()
    SHA_PATH.write_text("%s  %s\n" % (digest, ZIP_PATH.name), encoding="utf-8")
    size_mib = ZIP_PATH.stat().st_size / (1024 * 1024)
    print("Wrote %s (%.1f MiB)" % (ZIP_PATH.name, size_mib))
    print("SHA-256 %s" % digest)


def main() -> int:
    parser = argparse.ArgumentParser(description="Build the downloadable Windows ZIP of WORLDSEED.")
    parser.add_argument("--no-export", action="store_true", help="package the existing build/windows/Worldseed.exe")
    args = parser.parse_args()
    version = project_version()
    validate_release_sources(version)
    template = find_template()
    if not args.no_export:
        if template is None:
            print(
                "Windows export template not found. Install Godot %s export templates first:\n"
                "  https://github.com/godotengine/godot/releases/tag/4.8-stable\n"
                "or put windows_release_x86_64.exe in ~/.local/share/godot/export_templates/%s/." % (GODOT_VERSION, GODOT_VERSION),
                file=sys.stderr,
            )
            return 1
        godot = find_godot()
        if godot is None:
            print("Godot 4.8 binary not found. Set GODOT_BIN to its path.", file=sys.stderr)
            return 1
        run_export(godot)
    validate_exe()
    build_zip()
    print("Packaged WORLDSEED %s." % version)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
