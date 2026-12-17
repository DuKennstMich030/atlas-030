#!/usr/bin/env python3
"""Applies the ATLAS 030 share bridge to generated platform runners.

The android/ and ios/ folders are generated in CI with `flutter create`, so the
native handlers for the MethodChannel
`com.dukennstmich030.atlas030/platform_bridge` live in native/ and are patched
in afterwards. Running the script twice is safe.

Usage: python3 tool/apply_platform_bridge.py android|ios [project_root]
"""

import re
import sys
from pathlib import Path

DEFAULT_ROOT = Path(__file__).resolve().parent.parent
BRIDGE = "AtlasPlatformBridge"
FILE_PROVIDER = "androidx.core.content.FileProvider"

# Inserted right before </application>, which keeps its own indentation.
PROVIDER_XML = """    <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>
    """

REGISTRANT = re.compile(
    r"(?m)^(?P<indent>[ \t]*)GeneratedPluginRegistrant\.register\(with: "
    r"(?P<registry>[^)]+)\)[ \t]*$"
)


def apply_android(root: Path) -> None:
    main = root / "android" / "app" / "src" / "main"
    activities = sorted(main.glob("kotlin/**/MainActivity.kt"))
    if len(activities) != 1:
        raise SystemExit(
            f"Expected one generated MainActivity.kt, found {len(activities)}."
        )
    activity = activities[0]
    package = re.search(
        r"^package\s+([\w.]+)", activity.read_text(encoding="utf-8"), re.MULTILINE
    )
    if package is None:
        raise SystemExit(f"{activity} has no package declaration.")
    template = (root / "native" / "android" / "MainActivity.kt").read_text(
        encoding="utf-8"
    )
    activity.write_text(
        re.sub(
            r"^package\s+[\w.]+",
            f"package {package.group(1)}",
            template,
            count=1,
            flags=re.MULTILINE,
        ),
        encoding="utf-8",
    )

    paths = main / "res" / "xml" / "file_paths.xml"
    paths.parent.mkdir(parents=True, exist_ok=True)
    paths.write_text(
        (root / "native" / "android" / "res" / "xml" / "file_paths.xml").read_text(
            encoding="utf-8"
        ),
        encoding="utf-8",
    )

    manifest_path = main / "AndroidManifest.xml"
    manifest = manifest_path.read_text(encoding="utf-8")
    if FILE_PROVIDER not in manifest:
        anchor = manifest.rfind("</application>")
        if anchor < 0:
            raise SystemExit(f"{manifest_path} has no </application> tag.")
        manifest_path.write_text(
            manifest[:anchor] + PROVIDER_XML + manifest[anchor:], encoding="utf-8"
        )
    print(f"Android share bridge applied ({package.group(1)}).")


def apply_ios(root: Path) -> None:
    delegate_path = root / "ios" / "Runner" / "AppDelegate.swift"
    if not delegate_path.is_file():
        raise SystemExit(
            f"{delegate_path} not found; run `flutter create --platforms=ios .` first."
        )
    delegate = delegate_path.read_text(encoding="utf-8")
    if BRIDGE in delegate:
        print("iOS share bridge already applied.")
        return
    match = REGISTRANT.search(delegate)
    if match is None:
        raise SystemExit(f"{delegate_path} does not register generated plugins.")
    indent = match.group("indent")
    registry = match.group("registry").strip()
    registration = (
        f'\n{indent}if let registrar = {registry}.registrar(forPlugin: "{BRIDGE}") {{\n'
        f"{indent}  {BRIDGE}.register(with: registrar)\n"
        f"{indent}}}"
    )
    bridge = (root / "native" / "ios" / f"{BRIDGE}.swift").read_text(encoding="utf-8")
    # AppDelegate.swift already imports Flutter and UIKit.
    bridge_body = re.sub(r"(?m)^import \w+\n", "", bridge).strip()
    delegate = delegate[: match.end()] + registration + delegate[match.end() :]
    delegate_path.write_text(
        delegate.rstrip() + "\n\n" + bridge_body + "\n", encoding="utf-8"
    )
    print(f"iOS share bridge applied (registry: {registry}).")


def main(argv: list[str]) -> None:
    targets = {"android": apply_android, "ios": apply_ios}
    if len(argv) not in (2, 3) or argv[1] not in targets:
        raise SystemExit(
            "Usage: python3 tool/apply_platform_bridge.py android|ios [project_root]"
        )
    root = Path(argv[2]).resolve() if len(argv) == 3 else DEFAULT_ROOT
    targets[argv[1]](root)


if __name__ == "__main__":
    main(sys.argv)
