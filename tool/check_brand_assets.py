#!/usr/bin/env python3
"""Fail-fast guard for the ATLAS 030 2027 brand assets.

Usage:
  python3 tool/check_brand_assets.py
      Verifies that every required 2027 asset exists, is non-empty and carries
      the magic bytes of its real format (no renamed JPEGs), and that no
      `.png.jpg` duplicates are left in assets/images.

  python3 tool/check_brand_assets.py --icons-config android [ios] [web]
      Runs the same checks, then prints pubspec.yaml with the
      `flutter_launcher_icons` platforms limited to the given runners, for
      `dart run flutter_launcher_icons -f <file>`.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
JPEG_MAGIC = b"\xff\xd8\xff"

REQUIRED = {
    "assets/images/app_icon_2027.png": "png",
    "assets/images/icon/app_icon_2027_foreground.png": "png",
    "assets/images/creator_m_2027.png": "png",
    "assets/images/home_bg_2027_v2.jpg": "jpeg",
}

PLATFORMS = ("android", "ios", "web")


def detect_format(path: Path) -> str | None:
    with path.open("rb") as handle:
        head = handle.read(8)
    if head.startswith(PNG_MAGIC):
        return "png"
    if head.startswith(JPEG_MAGIC):
        return "jpeg"
    return None


def check(root: Path = ROOT) -> list[str]:
    errors = []
    for relative, expected in REQUIRED.items():
        path = root / relative
        if not path.is_file():
            errors.append(f"{relative} fehlt (required 2027 asset is missing).")
            continue
        if path.stat().st_size == 0:
            errors.append(f"{relative} ist leer (file is empty).")
            continue
        actual = detect_format(path)
        if actual != expected:
            errors.append(
                f"{relative} ist kein echtes {expected.upper()} "
                f"(header: {actual or 'unbekannt'}). Re-encode instead of renaming."
            )
    images = root / "assets/images"
    if images.is_dir():
        for stale in sorted(images.rglob("*.png.jpg")):
            errors.append(
                f"{stale.relative_to(root)} ist ein .png.jpg-Duplikat; "
                "re-encode to PNG and delete it."
            )
    return errors


def icons_config(pubspec: str, platforms: set[str]) -> str:
    """Returns [pubspec] with launcher icon platforms outside [platforms] off."""
    block = re.search(r"(?ms)^flutter_launcher_icons:\n(?:(?:[ \t]+.*|)\n)*", pubspec)
    if block is None:
        raise SystemExit("::error title=Brand assets::flutter_launcher_icons block not found")
    text = block.group(0)
    for platform in ("android", "ios"):
        text, count = re.subn(
            rf"(?m)^(  {platform}:) \w+$",
            rf"\1 {'true' if platform in platforms else 'false'}",
            text,
        )
        if count != 1:
            raise SystemExit(f"::error title=Brand assets::'{platform}' flag not found")
    text, count = re.subn(
        r"(?m)^(  web:\n    generate:) \w+$",
        rf"\1 {'true' if 'web' in platforms else 'false'}",
        text,
    )
    if count != 1:
        raise SystemExit("::error title=Brand assets::'web.generate' flag not found")
    return pubspec[: block.start()] + text + pubspec[block.end() :]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--icons-config", nargs="+", choices=PLATFORMS, metavar="PLATFORM")
    args = parser.parse_args()

    errors = check()
    if errors:
        for error in errors:
            print(f"::error title=2027 brand assets::{error}", file=sys.stderr)
        print(
            "Brand asset check failed; flutter_launcher_icons was not run.",
            file=sys.stderr,
        )
        return 1
    if args.icons_config:
        sys.stdout.write(icons_config((ROOT / "pubspec.yaml").read_text(), set(args.icons_config)))
    else:
        print(f"2027 brand assets OK ({len(REQUIRED)} files).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
