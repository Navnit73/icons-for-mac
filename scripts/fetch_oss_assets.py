#!/usr/bin/env python3
"""
Downloads pinned versions of open-source SVG icon assets and original LICENSE files
for Folder Studio (Lucide, Tabler, Phosphor, Twemoji).
All downloaded assets are stored locally so Folder Studio works 100% offline.
"""
import concurrent.futures
import json
import os
import sys
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "FolderStudio" / "Resources"

LUCIDE_TAG = "0.469.0"
TABLER_TAG = "v3.25.0"
PHOSPHOR_TAG = "v2.0.8"
TWEMOJI_TAG = "v14.0.2"

LUCIDE_ICONS = [
    "code", "code-xml", "terminal", "git-branch", "git-commit-horizontal", "git-pull-request",
    "database", "server", "cpu", "bug", "braces", "file-code", "layers", "globe", "cloud",
    "shield", "lock", "key", "wrench", "cog", "package", "boxes", "workflow",
    "briefcase", "file-text", "folder", "folder-open", "chart-bar", "chart-pie",
    "trending-up", "users", "building-2", "calendar", "clipboard-list", "mail", "target",
    "receipt", "landmark", "wallet", "credit-card", "coins", "calculator",
    "camera", "image", "film", "video", "music", "headphones", "download", "plane",
    "compass", "map", "heart", "house", "star", "sparkles", "sun", "moon", "flame",
    "book-open", "graduation-cap", "notebook", "pencil", "microscope", "flask-conical",
    "library", "award", "bookmark", "lightbulb",
    "palette", "pen-tool", "brush", "scissors", "wand-sparkles", "shapes", "aperture", "clapperboard",
    "gamepad-2", "trophy", "joystick", "dice-5", "swords", "crown", "rocket", "zap",
    "coffee", "leaf", "archive", "inbox", "tag", "bell", "clock", "search"
]

TABLER_ICONS = [
    "code", "terminal-2", "brand-git", "database", "server", "api", "binary",
    "world-www", "cloud-computing", "bug", "brackets", "cpu", "device-laptop",
    "briefcase", "chart-bar", "chart-pie", "report-analytics", "presentation",
    "file-invoice", "coin", "pig-money", "building-bank", "users-group", "calendar-event",
    "photo", "movie", "music", "headphones", "cloud-download", "luggage", "home-2",
    "book", "school", "notes", "atom", "math", "certificate", "language",
    "palette", "brush", "vector", "camera", "video", "typography", "color-swatch",
    "device-gamepad-2", "trophy", "cards", "chess", "rocket", "bolt", "diamond",
    "folder", "heart", "star", "sparkles", "flame", "leaf"
]

PHOSPHOR_ICONS = [
    ("duotone", "code-duotone"),
    ("duotone", "terminal-window-duotone"),
    ("duotone", "git-branch-duotone"),
    ("duotone", "database-duotone"),
    ("duotone", "cloud-duotone"),
    ("duotone", "cpu-duotone"),
    ("duotone", "rocket-launch-duotone"),
    ("duotone", "briefcase-duotone"),
    ("duotone", "chart-line-up-duotone"),
    ("duotone", "currency-dollar-duotone"),
    ("duotone", "bank-duotone"),
    ("duotone", "file-text-duotone"),
    ("duotone", "users-three-duotone"),
    ("duotone", "camera-duotone"),
    ("duotone", "music-notes-duotone"),
    ("duotone", "film-strip-duotone"),
    ("duotone", "image-duotone"),
    ("duotone", "airplane-tilt-duotone"),
    ("duotone", "house-duotone"),
    ("duotone", "heart-duotone"),
    ("duotone", "star-duotone"),
    ("duotone", "sparkle-duotone"),
    ("duotone", "fire-duotone"),
    ("duotone", "book-open-duotone"),
    ("duotone", "graduation-cap-duotone"),
    ("duotone", "flask-duotone"),
    ("duotone", "notebook-duotone"),
    ("duotone", "paint-brush-duotone"),
    ("duotone", "palette-duotone"),
    ("duotone", "pen-nib-duotone"),
    ("duotone", "aperture-duotone"),
    ("duotone", "game-controller-duotone"),
    ("duotone", "trophy-duotone"),
    ("duotone", "crown-duotone"),
    ("duotone", "lightning-duotone"),
    ("duotone", "planet-duotone"),
    ("duotone", "leaf-duotone"),
    ("duotone", "coffee-duotone"),
    ("duotone", "shield-check-duotone"),
    ("duotone", "folder-star-duotone"),
    ("fill", "heart-fill"),
    ("fill", "star-fill"),
    ("fill", "lightning-fill"),
    ("fill", "crown-fill"),
    ("fill", "rocket-launch-fill"),
    ("fill", "game-controller-fill"),
    ("fill", "camera-fill"),
    ("fill", "music-notes-fill"),
    ("fill", "code-fill"),
    ("fill", "briefcase-fill"),
]

# Twemoji codepoints (lowercase hex joined by '-', without fe0f where Twemoji omits it)
TWEMOJI_CODEPOINTS = [
    "1f600", "1f602", "1f60e", "1f60d", "1f914", "1f973", "1f929", "1f64c",
    "2764", "1f525", "2b50", "1f680", "1f308", "1f338", "1f30d", "1f3e0",
    "1f4c1", "1f4c2", "1f4da", "1f4bb", "1f3ae", "1f3b5", "1f4f7", "1f4b0",
    "1f393", "1f9d1-200d-1f4bb", "1f4bc", "1f4c8", "1f4ca", "1f4dd", "1f4ce",
    "1f512", "1f511", "1f527", "2699", "1f4e6", "1f3a8", "1f3ac", "1f3a7",
    "1f4f1", "1f4a1", "1f3af", "1f3c6", "1f451", "1f48e", "26a1", "2728",
    "1f31f", "1f340", "1f33f", "1f335", "1f33b", "1f30a", "1f319", "2600",
    "2615", "1f355", "1f370", "1f353", "1f34e", "1f98a", "1f431", "1f436",
    "1f984", "1f98b", "1f422", "2708", "1f5fa", "1f3d4", "1f3d6", "1f697",
    "1f3e6", "1f4b3", "1f4b8", "1f9ee", "1f52c", "1f9ea", "1f4d6", "1f5c2",
    "1f5d3", "1f4e7", "1f3b2", "1f579", "1f3b8", "1f3b9", "1f4f8", "1f58c",
    "1f9e0", "1f916", "1f47e", "1f389", "1f381", "1f4cc", "1f3f7", "1f50d"
]

LICENSES = [
    ("LUCIDE-LICENSE.txt", f"https://raw.githubusercontent.com/lucide-icons/lucide/{LUCIDE_TAG}/LICENSE"),
    ("TABLER-LICENSE.txt", f"https://raw.githubusercontent.com/tabler/tabler-icons/{TABLER_TAG}/LICENSE"),
    ("PHOSPHOR-LICENSE.txt", f"https://raw.githubusercontent.com/phosphor-icons/core/{PHOSPHOR_TAG}/LICENSE"),
    ("TWEMOJI-LICENSE.txt", f"https://raw.githubusercontent.com/twitter/twemoji/{TWEMOJI_TAG}/LICENSE"),
    ("TWEMOJI-LICENSE-GRAPHICS.txt", f"https://raw.githubusercontent.com/twitter/twemoji/{TWEMOJI_TAG}/LICENSE-GRAPHICS"),
]


def fetch(url: str, dest: Path, expect_svg: bool = True) -> tuple[str, bool, str]:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 20:
        return (str(dest.name), True, "cached")
    req = urllib.request.Request(url, headers={"User-Agent": "FolderStudio-AssetFetcher/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            data = resp.read()
        if expect_svg:
            ET.fromstring(data)
        dest.write_bytes(data)
        return (str(dest.name), True, "downloaded")
    except Exception as e:
        return (str(dest.name), False, f"{e} ({url})")


def main():
    jobs = []
    # Licenses
    for fname, url in LICENSES:
        jobs.append((url, RES / "Licenses" / fname, False, "license"))
    # Lucide
    for name in LUCIDE_ICONS:
        url = f"https://raw.githubusercontent.com/lucide-icons/lucide/{LUCIDE_TAG}/icons/{name}.svg"
        jobs.append((url, RES / "Icons" / "lucide" / f"{name}.svg", True, "lucide"))
    # Tabler
    for name in TABLER_ICONS:
        url = f"https://raw.githubusercontent.com/tabler/tabler-icons/{TABLER_TAG}/icons/outline/{name}.svg"
        jobs.append((url, RES / "Icons" / "tabler" / f"{name}.svg", True, "tabler"))
    # Phosphor
    for style, name in PHOSPHOR_ICONS:
        url = f"https://raw.githubusercontent.com/phosphor-icons/core/{PHOSPHOR_TAG}/assets/{style}/{name}.svg"
        jobs.append((url, RES / "Icons" / "phosphor" / f"{name}.svg", True, "phosphor"))
    # Twemoji
    for cp in TWEMOJI_CODEPOINTS:
        url = f"https://raw.githubusercontent.com/twitter/twemoji/{TWEMOJI_TAG}/assets/svg/{cp}.svg"
        jobs.append((url, RES / "Emojis" / "twemoji" / f"{cp}.svg", True, "twemoji"))

    counts = {"license": 0, "lucide": 0, "tabler": 0, "phosphor": 0, "twemoji": 0}
    failures = []

    with concurrent.futures.ThreadPoolExecutor(max_workers=20) as ex:
        fut_map = {ex.submit(fetch, u, d, is_svg): (kind, d.name) for (u, d, is_svg, kind) in jobs}
        for fut in concurrent.futures.as_completed(fut_map):
            kind, fname = fut_map[fut]
            name, ok, msg = fut.result()
            if ok:
                counts[kind] += 1
            else:
                failures.append((kind, fname, msg))

    manifest = {
        "collections": [
            {
                "id": "lucide",
                "name": "Lucide Icons",
                "version": LUCIDE_TAG,
                "license": "ISC",
                "licenseFile": "Licenses/LUCIDE-LICENSE.txt",
                "repository": "https://github.com/lucide-icons/lucide",
                "website": "https://lucide.dev/",
                "assetDirectory": "Icons/lucide",
                "files": sorted([p.name for p in (RES / "Icons" / "lucide").glob("*.svg")])
            },
            {
                "id": "tabler",
                "name": "Tabler Icons",
                "version": TABLER_TAG,
                "license": "MIT",
                "licenseFile": "Licenses/TABLER-LICENSE.txt",
                "repository": "https://github.com/tabler/tabler-icons",
                "website": "https://tabler.io/icons",
                "assetDirectory": "Icons/tabler",
                "files": sorted([p.name for p in (RES / "Icons" / "tabler").glob("*.svg")])
            },
            {
                "id": "phosphor",
                "name": "Phosphor Icons",
                "version": PHOSPHOR_TAG,
                "license": "MIT",
                "licenseFile": "Licenses/PHOSPHOR-LICENSE.txt",
                "repository": "https://github.com/phosphor-icons/core",
                "website": "https://phosphoricons.com/",
                "assetDirectory": "Icons/phosphor",
                "files": sorted([p.name for p in (RES / "Icons" / "phosphor").glob("*.svg")])
            },
            {
                "id": "twemoji",
                "name": "Twemoji",
                "version": TWEMOJI_TAG,
                "license": "MIT (Code) / CC BY 4.0 (Graphics)",
                "licenseFile": "Licenses/TWEMOJI-LICENSE-GRAPHICS.txt",
                "repository": "https://github.com/twitter/twemoji",
                "website": "https://github.com/twitter/twemoji",
                "attribution": "Emoji graphics from Twemoji (Copyright 2020 Twitter, Inc and other contributors), licensed under CC-BY 4.0.",
                "assetDirectory": "Emojis/twemoji",
                "files": sorted([p.name for p in (RES / "Emojis" / "twemoji").glob("*.svg")])
            }
        ]
    }
    (RES / "Licenses" / "asset_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")

    print("Downloaded counts:", counts)
    if failures:
        print(f"Failures ({len(failures)}):")
        for f in failures[:20]:
            print("  ", f)
    return 0 if sum(counts.values()) > 200 else 1


if __name__ == "__main__":
    sys.exit(main())
