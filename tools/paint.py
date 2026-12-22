"""Paints the JSON written by tests/dump.lua:  python paint.py addon_folder game_fonts game_icons in.json out.png [scale] [clear]"""
import json
import os
import re
import sys
import zlib
from functools import lru_cache

from PIL import Image, ImageChops, ImageDraw, ImageFont

addon, fonts, icons, src, out = sys.argv[1:6]
Z = float(sys.argv[6]) if len(sys.argv) > 6 else 1.4
FACES = {"philosopher": f"{addon}/Fonts/Philosopher-Regular.ttf", "ptsans": f"{addon}/Fonts/PT_Sans-Web-Regular.ttf"}
data = json.load(open(src, encoding="utf-8"))
W, H = round(data["width"] * Z), round(data["height"] * Z)
img = Image.new("RGBA", (W, H))
d = ImageDraw.Draw(img)
CLEAR = "clear" in sys.argv[7:]
for y in range(0 if CLEAR else H):
    t = y / H
    d.line([(0, y), (W, y)], fill=(int(96 - 40 * t), int(110 - 38 * t), int(96 - 52 * t), 255))


@lru_cache(None)
def load(path):
    return Image.open(path).convert("RGBA")


@lru_cache(None)
def font(name, cyrillic, size):
    if name in FACES:
        return ImageFont.truetype(FACES[name], size)
    file = "friz" if name == "game" else name
    if cyrillic and name in ("game", "morpheus"):
        file += "_cyr"
    return ImageFont.truetype(f"{fonts}/{file}.ttf", size)


def sliced(im, m, w, h, k):
    """Corners keep their size, everything between them repeats. k: screen pixels per texture pixel."""
    im = im.resize((max(round(im.width * k), 1), max(round(im.height * k), 1)), Image.LANCZOS)
    l, t, r, b = (round(v * k) for v in m)
    l, r, t, b = min(l, w // 2), min(r, w - w // 2), min(t, h // 2), min(b, h - h // 2)
    iw, ih = im.size
    o = Image.new("RGBA", (w, h))
    for a, c, A, C in ((0, l, 0, l), (l, iw - r, l, w - r), (iw - r, iw, w - r, w)):
        for e, g, E, G in ((0, t, 0, t), (t, ih - b, t, h - b), (ih - b, ih, h - b, h)):
            if C <= A or G <= E:
                continue
            part = im.crop((a, e, max(c, a + 1), max(g, e + 1)))
            for x in range(A, C, part.width):
                for y in range(E, G, part.height):
                    o.paste(part.crop((0, 0, min(part.width, C - x), min(part.height, G - y))), (x, y))
    return o


def picture(e, w, h):
    name = e["file"].replace("\\", "/").split("/")[-1]
    own = "!Overseer/Art/" in e["file"].replace("\\", "/")
    path = f"{addon}/Art/{name}" if own else f"{icons}/{name.lower()}.blp"
    if not own and not os.path.exists(path):
        k = zlib.crc32(name.encode())
        return Image.new("RGBA", (w, h), (60 + k % 150, 60 + k // 150 % 130, 60 + k // 9999 % 150, 255))
    im = load(path)
    if e.get("coords"):
        l, r, t, b = e["coords"]
        im = im.crop((round(l * im.width), round(t * im.height), round(r * im.width), round(b * im.height)))
    return sliced(im, e["slice"], w, h, e["scale"] * Z) if e.get("slice") else im.resize((w, h), Image.LANCZOS)


def put(layer, x, y, clip, add):
    global img
    full = Image.new("RGBA", (W, H))
    full.paste(layer, (x, y))
    if clip:
        mask = Image.new("L", (W, H))
        box = [round(clip[0] * Z), round(H - clip[3] * Z), round(clip[2] * Z), round(H - clip[1] * Z)]
        if box[2] <= box[0] or box[3] <= box[1]:
            return
        mask.paste(255, box)
        full.putalpha(ImageChops.multiply(full.getchannel("A"), mask))
    if add:
        a = full.getchannel("A")
        rgb = ImageChops.multiply(full.convert("RGB"), Image.merge("RGB", (a, a, a)))
        img = Image.merge("RGBA", (*ImageChops.add(img.convert("RGB"), rgb).split(), img.getchannel("A")))
    else:
        img = Image.alpha_composite(img, full)


for e in sorted(data["items"], key=lambda e: (e["strata"], e["level"], e["layer"], e["sub"], e["order"])):
    l, b, w, h = e["rect"]
    x, y, pw, ph = round(l * Z), round(H - (b + h) * Z), max(round(w * Z), 1), max(round(h * Z), 1)
    if x > W or y > H or x + pw < 0 or y + ph < 0:
        continue
    add = False
    if "lines" in e:
        s = e["scale"]
        px = max(round(e["size"] * s * Z), 6)
        layer = Image.new("RGBA", (pw + 40, ph + 24))
        dr = ImageDraw.Draw(layer)
        shade = tuple(int(v * 255) for v in e.get("shadow") or [0, 0, 0, 0.8])
        for i, line in enumerate(e["lines"]):
            col = tuple(int(c * 255) for c in e["color"][:3])
            parts, cur = [], col
            for p in re.split(r"(\|c[0-9a-fA-F]{8}|\|r)", line):
                if p.startswith("|c"):
                    cur = tuple(int(p[4 + k:6 + k], 16) for k in (0, 2, 4))
                elif p == "|r":
                    cur = col
                elif p:
                    parts.append((p, cur))
            face = font(e.get("face") or "game", bool(re.search("[\u0400-\u04ff]", line)), px)
            total = sum(face.getlength(p) for p, _ in parts)
            cx = {"LEFT": 0, "CENTER": (pw - total) / 2, "RIGHT": pw - total}[e["justify"]]
            # One base line for every font, as in the game.
            ty = i * (e["size"] + e["spacing"]) * s * Z + px * 0.84
            for p, c in parts:
                dr.text((cx + 5, ty + 5), p, font=face, fill=shade, anchor="ls")
                dr.text((cx + 4, ty + 4), p, font=face, fill=c + (255,), anchor="ls")
                cx += face.getlength(p)
        x, y = x - 4, y - 4
    elif e.get("fill"):
        layer = Image.new("RGBA", (pw, ph), tuple(int(c * 255) for c in e["fill"]))
    elif e.get("file"):
        layer = picture(e, pw, ph)
        add = e.get("blend") == "ADD"
    else:
        continue
    t = e.get("tint") or [1, 1, 1, 1]
    ch = list(layer.split())
    for i in range(3):
        if t[i] < 1:
            ch[i] = ch[i].point(lambda v, m=t[i]: int(v * m))
    a = t[3] * e["alpha"]
    if a < 1:
        ch[3] = ch[3].point(lambda v: int(v * a))
    put(Image.merge("RGBA", ch), x, y, e.get("clip"), add)
(img if CLEAR else img.convert("RGB")).save(out)
