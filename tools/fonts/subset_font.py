"""Subset the brush font to the characters used in scripts and scenes."""

import argparse
from pathlib import Path
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "tools" / "fonts" / "source" / "YujiSyuku-Regular.ttf"
DEFAULT_OUT = ROOT / "assets" / "fonts" / "YujiSyuku-Regular.ttf"


def collect_chars():
    """Returns the code points used in scripts and scenes plus printable ASCII.

    Exits the process if no script or scene files are found.
    """
    files = sorted((ROOT / "scripts").rglob("*.gd")) + sorted((ROOT / "scenes").rglob("*.tscn"))
    if not files:
        sys.exit("no script or scene files found")
    codes = set(range(0x20, 0x7F))
    for path in files:
        codes.update(ord(c) for c in path.read_text(encoding="utf-8") if ord(c) >= 0x20)
    return codes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()

    codes = collect_chars()
    font = TTFont(SOURCE, recalcTimestamp=False)
    cmap = font.getBestCmap()
    missing = sorted(code for code in codes if code not in cmap)
    if missing:
        listed = " ".join(f"{chr(code)}(U+{code:04X})" for code in missing)
        print(f"missing: {listed}", file=sys.stderr)
        sys.exit(1)

    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=codes)
    subsetter.subset(font)
    font.save(args.out)
    print(f"chars={len(codes)} size={args.out.stat().st_size}")


if __name__ == "__main__":
    main()
