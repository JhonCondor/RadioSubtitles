"""Build mod_files/vise/fonts/radio_vi.ttf from Noto Sans Bold (SIL Open Font License 1.1).

VISE only rasterises U+0020..U+00FF of a script's font, so the Vietnamese letters outside that
range take the place of characters the subtitles don't use. VI_GLYPHS in radio_subtitles.luau is
the one table of those places: run this again after changing it.

Usage: python scripts/build_vi_font.py NotoSans-Bold.ttf   (needs fontTools)
"""
import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1] / "mod_files" / "vise"


def slots() -> dict[int, int]:
    source = (ROOT / "radio_subtitles.luau").read_text(encoding="utf-8")
    table = source.split("local VI_GLYPHS", 1)[1].split("\n}\n", 1)[0]
    pairs = re.findall(r'\["(.)"\]="\\u\{([0-9A-F]+)\}"', table)
    found = {int(place, 16): ord(letter) for letter, place in pairs}
    if len(found) != len(pairs):
        raise SystemExit("two letters share a place in VI_GLYPHS")
    return found


def main() -> None:
    font = TTFont(sys.argv[1])
    letters = font.getBestCmap()
    cmap = {code: letters[code] for code in range(0x20, 0x100) if code in letters}
    cmap.update({place: letters[letter] for place, letter in slots().items()})

    options = subset.Options(layout_features=[], name_IDs=[0, 1, 2, 5, 7, 13, 14], hinting=False)
    subsetter = subset.Subsetter(options)
    subsetter.populate(glyphs=cmap.values())
    subsetter.subset(font)
    for table in font["cmap"].tables:
        table.cmap = dict(cmap)
    font["name"].setName("Radio Subtitles VI", 1, 3, 1, 0x409)
    font.save(ROOT / "fonts" / "radio_vi.ttf")
    print(f"radio_vi.ttf: {len(cmap)} characters, {len(slots())} of them Vietnamese")


if __name__ == "__main__":
    main()
