"""Redraws the FOKUS mark from logo.png as clean geometry and writes every launcher icon.

Usage: python tool/make_icons.py   (needs Pillow)
"""
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
NAVY, INDIGO, MINT, WHITE = (3, 18, 68), (96, 88, 254), (74, 243, 183), (255, 255, 255)
LEFT, TOP, SIDE = 513, 148, 510  # the rounded square inside logo.png
S = 8  # supersampling


def mark(mono=False):
    """The brackets, ring and hands on a transparent SIDE x SIDE square."""
    img = Image.new("RGBA", (SIDE * S, SIDE * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def p(x, y):
        return ((x - LEFT) * S, (y - TOP) * S)

    def dot(x, y, r, c):
        d.ellipse([p(x - r, y - r), p(x + r, y + r)], fill=c)

    def bar(x0, y0, x1, y1, r, c):
        d.rounded_rectangle([p(x0, y0), p(x1, y1)], radius=r * S, fill=c)

    cx, cy = 768, 409
    # Brackets: one corner, mirrored to the other three.
    w, x0, y0, rad = 27, 584, 223, 82
    for sx in (1, -1):
        for sy in (1, -1):
            layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
            ld = ImageDraw.Draw(layer)
            ld.arc([p(x0, y0), p(x0 + 2 * rad, y0 + 2 * rad)], 180, 270, fill=WHITE, width=w * S)
            ld.rounded_rectangle([p(x0 + rad - 8, y0), p(705, y0 + w)], radius=6 * S, fill=WHITE)
            ld.rounded_rectangle([p(x0, y0 + rad - 8), p(x0 + w, 336)], radius=6 * S, fill=WHITE)
            if sx < 0:
                layer = layer.transpose(Image.FLIP_LEFT_RIGHT)
            if sy < 0:
                layer = layer.transpose(Image.FLIP_TOP_BOTTOM)
            # The source brackets are centred a little off the square's own centre.
            dx = 0 if sx > 0 else (584 + 953 - 2 * LEFT - SIDE) * S
            dy = 0 if sy > 0 else (223 + 585 - 2 * TOP - SIDE) * S
            img.alpha_composite(layer.transform(img.size, Image.AFFINE, (1, 0, -dx, 0, 1, -dy)))
    d = ImageDraw.Draw(img)

    def segment(a0, a1, color, outer=140, inner=98, corner=8):
        """A ring piece with softened corners, drawn as an inset shape stroked by a round pen."""
        pts = []
        for r, order in ((outer - corner, 1), (inner + corner, -1)):
            pad = math.degrees(corner / r)
            steps = [a0 + pad + (a1 - a0 - 2 * pad) * i / 240 for i in range(241)][::order]
            pts += [p(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in steps]
        d.polygon(pts, fill=color)
        d.line(pts + pts[:1], fill=color, width=2 * corner * S, joint="curve")
        for x, y in pts:
            d.ellipse([x - corner * S, y - corner * S, x + corner * S, y + corner * S], fill=color)

    segment(-2, 271, WHITE if mono else INDIGO)
    segment(279.5, 349, WHITE if mono else MINT)
    # Hands.
    bar(756, 348, 780, 419, 11, WHITE)
    d.line([p(768, 407), p(818, 432)], fill=WHITE, width=24 * S)
    dot(768, 407, 12, WHITE)
    dot(818, 432, 12, WHITE)
    return img


def save(img, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def on_navy(shape, scale=1.0, rounded=False):
    n = SIDE * S
    bg = Image.new("RGBA", (n, n), (0, 0, 0, 0) if rounded else NAVY + (255,))
    if rounded:
        ImageDraw.Draw(bg).rounded_rectangle([0, 0, n - 1, n - 1], radius=128 * S, fill=NAVY)
    m = shape.resize((int(n * scale),) * 2, Image.LANCZOS)
    bg.alpha_composite(m, ((n - m.width) // 2,) * 2)
    return bg


def inset(shape, scale):
    out = Image.new("RGBA", shape.size, (0, 0, 0, 0))
    m = shape.resize((int(shape.width * scale),) * 2, Image.LANCZOS)
    out.alpha_composite(m, ((shape.width - m.width) // 2,) * 2)
    return out


def wordmark():
    src = Image.open(ROOT / "logo.png").convert("RGB").crop((310, 700, 1226, 910))
    for name, ink in (("wordmark_dark", WHITE), ("wordmark_light", NAVY)):
        out = Image.new("RGBA", src.size)
        px = []
        for i, (r, g, b) in enumerate(src.get_flattened_data()):
            x, y = i % src.width, i // src.width
            play = (x - 268) ** 2 + (y - 104) ** 2 < 50**2  # inside the letter O
            base = MINT if play else NAVY
            alpha = max(0, min(255, round((253 - r) * 255 / (253 - base[0]))))
            px.append((base if play else ink) + (alpha if alpha > 10 else 0,))
        out.putdata(px)
        out.save(ROOT / f"assets/images/{name}.png", optimize=True)


def main():
    m = mark()
    full = on_navy(m)
    save(on_navy(m, rounded=True), ROOT / "assets/images/icon.png", 384)
    save(full, ROOT / "store/icon-1024.png", 1024)
    save(full, ROOT / "store/icon-512.png", 512)
    fore, mono = inset(m, 0.66), inset(mark(mono=True), 0.66)
    for name, k in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        save(on_navy(m, rounded=True), RES / f"mipmap-{name}/ic_launcher.png", int(48 * k))
        save(fore, RES / f"mipmap-{name}/ic_launcher_foreground.png", int(108 * k))
        save(mono, RES / f"mipmap-{name}/ic_launcher_monochrome.png", int(108 * k))
    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for e in json.loads((ios / "Contents.json").read_text())["images"]:
        size = round(float(e["size"].split("x")[0]) * int(e["scale"][0]))
        full.convert("RGB").resize((size, size), Image.LANCZOS).save(ios / e["filename"])
    wordmark()


main()
