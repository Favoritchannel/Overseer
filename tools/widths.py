"""Writes tests/widths.lua: which letters every font of the addon really has and how wide they are.

  python tools/widths.py <folder with the fonts of the game>
The folder holds friz, friz_cyr, nimrod, arial, morpheus and morpheus_cyr (.ttf), taken from the client.
With the table the tests notice a missing letter and a text that does not fit, in every language and every font.
"""
import pathlib
import struct
import sys

from PIL import ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = pathlib.Path(sys.argv[1])
OWN = ROOT / "!Overseer" / "Fonts"
# id: (file name the addon uses, Latin, Cyrillic)
FONTS = {
    "game": ("frizqt__.ttf", GAME / "friz.ttf", GAME / "friz_cyr.ttf"),
    "nimrod": ("nim_____.ttf", GAME / "nimrod.ttf", GAME / "nimrod.ttf"),
    "arial": ("arialn.ttf", GAME / "arial.ttf", GAME / "arial.ttf"),
    "morpheus": ("morpheus.ttf", GAME / "morpheus.ttf", GAME / "morpheus_cyr.ttf"),
    "philosopher": ("philosopher-regular.ttf", OWN / "Philosopher-Regular.ttf", OWN / "Philosopher-Regular.ttf"),
    "ptsans": ("pt_sans-web-regular.ttf", OWN / "PT_Sans-Web-Regular.ttf", OWN / "PT_Sans-Web-Regular.ttf"),
}


def letters(path):
    """Code points that lead to a real glyph, from the character map of the file."""
    b = path.read_bytes()

    def u16(p):
        return struct.unpack(">H", b[p:p + 2])[0]

    def u32(p):
        return struct.unpack(">I", b[p:p + 4])[0]

    start = next(u32(p + 8) for p in range(12, 12 + 16 * u16(4), 16) if b[p:p + 4] == b"cmap")
    found = set()
    for i in range(u16(start + 2)):
        if u16(start + 4 + 8 * i) == 1:
            continue
        t = start + u32(start + 8 + 8 * i)
        if u16(t) == 4:
            n = u16(t + 6)
            for k in range(0, n, 2):
                last, first = u16(t + 14 + k), u16(t + 16 + n + k)
                delta, jump = u16(t + 16 + 2 * n + k), u16(t + 16 + 3 * n + k)
                for c in range(first, min(last, 0xFFFE) + 1):
                    glyph = c
                    if jump:
                        glyph = u16(t + 16 + 3 * n + k + jump + 2 * (c - first))
                        if not glyph:
                            continue
                    if (glyph + delta) % 65536:
                        found.add(c)
        elif u16(t) == 12:
            for k in range(u32(t + 12)):
                found.update(range(u32(t + 16 + 12 * k), u32(t + 20 + 12 * k) + 1))
    return found


wanted = sorted({*range(32, 127), *range(0xA0, 0x180), *range(0x400, 0x492), *map(ord, "–—‘’‚“”„•…№€™")})
with open(ROOT / "tests" / "widths.lua", "w", encoding="utf-8", newline="\n") as f:
    f.write("return {\n\tfiles = {\n")
    for name, (file, _, _) in FONTS.items():
        f.write(f'\t\t["{file}"] = "{name}",\n')
    f.write("\t},\n")
    for name, (_, latin, cyrillic) in FONTS.items():
        f.write(f"\t{name} = {{\n")
        sides = [(ImageFont.truetype(str(p), 1000), letters(p)) for p in (latin, cyrillic)]
        for c in wanted:
            font, has = sides[0x400 <= c < 0x530]
            # A letter without any ink is as bad as a missing one.
            if c in has and (font.getmask(chr(c)).getbbox() or c in (32, 0xA0, 0xAD)):
                f.write(f"\t\t[{c}] = {font.getlength(chr(c)) / 1000:.3f},\n")
        f.write("\t},\n")
    f.write("}\n")
