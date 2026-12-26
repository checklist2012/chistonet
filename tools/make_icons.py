#!/usr/bin/env python3
import sys
from pathlib import Path
from PIL import Image

SIZES = {
    ".png": 57,
    "@2x.png": 114,
    "-60.png": 60,
    "-60@2x.png": 120,
    "-60@3x.png": 180,
    "-72.png": 72,
    "-72@2x.png": 144,
    "-76.png": 76,
    "-76@2x.png": 152,
    "-83.5@2x.png": 167,
}

ROOT = Path(__file__).resolve().parents[1]
MASK = ROOT / "art/icon-mask.png"

def main():
    if len(sys.argv) not in (3, 4):
        raise SystemExit(
            "usage: make_icons.py SOURCE OUTPUT_DIRECTORY [NAME]"
        )

    source = Image.open(sys.argv[1]).convert("RGBA")
    output = Path(sys.argv[2])
    prefix = sys.argv[3] if len(sys.argv) == 4 else "Icon"

    if source.width != source.height:
        raise SystemExit("Source must be square")

    mask = Image.open(MASK).convert("L")
    source.putalpha(
        mask.resize(source.size, Image.Resampling.LANCZOS)
    )

    output.mkdir(parents=True, exist_ok=True)

    for suffix, size in SIZES.items():
        path = output / (prefix + suffix)
        icon = source.resize(
            (size, size), Image.Resampling.LANCZOS
        )
        icon.save(path, optimize=True)
        print("OK:", path, size)

if __name__ == "__main__":
    main()
