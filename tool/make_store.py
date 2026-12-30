"""Composes Google Play and App Store pictures from the app's real screens.

Usage: flutter test test/site_shots_test.dart --dart-define=SHOTS=build/shots
       flutter test test/site_shots_test.dart --dart-define=SHOTS=build/shots_ios --dart-define=IOS=true
       flutter test test/site_shots_test.dart --dart-define=SHOTS=build/shots_ipad --dart-define=IOS=true --dart-define=IPAD=true
       python tool/make_store.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
TOP, NAVY, LINE, MUTED = (23, 21, 63), (10, 13, 36), (43, 47, 90), (174, 180, 216)
# Google Play refuses pictures more than twice as tall as wide, so the phone runs off the lower edge.
SHOTS = {
    "home": "Vaqtni belgilang va diqqatni jamlang",
    "apps": "Chalg‘ituvchi ilovalarni o‘zingiz tanlang",
    "plan": "Kuningizni oldindan rejalang",
    "stats": "Har kungi natijangizni ko‘ring",
}


def font(size, weight="ExtraBold"):
    return ImageFont.truetype(ROOT / f"assets/fonts/Inter-{weight}.ttf", size)


def canvas(w, h):
    fade = Image.linear_gradient("L").resize((w, h))
    return Image.composite(Image.new("RGB", (w, h), NAVY), Image.new("RGB", (w, h), TOP), fade)


def wrap(draw, text, face, width):
    lines = [""]
    for word in text.split():
        longer = f"{lines[-1]} {word}".strip()
        if draw.textlength(longer, font=face) <= width:
            lines[-1] = longer
        else:
            lines.append(word)
    return "\n".join(lines)


# Logical width of each device's shots, and where the invented bits sit on it.
WIDTH = {"shots": 390, "shots_ios": 430, "shots_ipad": 1032}
FAKES = {
    ("shots", "home"): (100, 40, 126, 84),
    ("shots", "apps"): (10, 469, 380, 628),
    ("shots_ios", "home"): (100, 40, 126, 84),
    ("shots_ipad", "home"): (336, 40, 362, 84),
}


def clean(folder, name, shot):
    """The test renderer has no emoji and lists an invented app: both go, in the page's own color beside them."""
    box = FAKES.get((folder, name))
    if box:
        x0, y0, x1, y1 = (round(v * shot.width / WIDTH[folder]) for v in box)
        strip = shot.crop((x1 + 1, y0, x1 + 2, y1)).resize((x1 - x0, y1 - y0))
        shot.paste(strip, (x0, y0))
    return shot


def phone(name, width, folder="shots"):
    shot = clean(folder, name, Image.open(ROOT / f"build/{folder}/{name}.png").convert("RGB"))
    shot = shot.resize((width, round(shot.height * width / shot.width)), Image.LANCZOS)
    edge = 14
    out = Image.new("RGBA", (width + 2 * edge, shot.height + 2 * edge))
    ImageDraw.Draw(out).rounded_rectangle([0, 0, out.width - 1, out.height - 1], 64, fill=(5, 7, 26), outline=LINE, width=3)
    mask = Image.new("L", shot.size)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, shot.width - 1, shot.height - 1], 52, fill=255)
    out.paste(shot, (edge, edge), mask)
    return out


def pages(prefix, size, face_size, top, width, folder):
    w, h = size
    for i, (name, title) in enumerate(SHOTS.items(), 1):
        page = canvas(w, h)
        d = ImageDraw.Draw(page)
        face = font(face_size)
        d.multiline_text((80, 110), wrap(d, title, face, w - 160), font=face, fill="white", spacing=14)
        body = phone(name, width, folder)
        page.paste(body, ((w - body.width) // 2, top), body)
        page.save(ROOT / f"store/{prefix}-{i}-{name}.png", optimize=True)


pages("play", (1080, 1920), 76, 400, 820, "shots")
# 1206x2622 is the 6.3-inch iPhone, the size App Store Connect asks for first; it scales the rest.
pages("ios", (1206, 2622), 90, 420, 980, "shots_ios")
pages("ipad", (2064, 2752), 112, 440, 1640, "shots_ipad")
# Apple's review asks for the page where the subscription is bought.
Image.open(ROOT / "build/shots_ios/paywall.png").convert("RGB").save(ROOT / "store/ios-review-paywall.png", optimize=True)

banner = canvas(1024, 500)
d = ImageDraw.Draw(banner)
mark = Image.open(ROOT / "site/img/wordmark.png").convert("RGBA")
mark = mark.resize((400, round(mark.height * 400 / mark.width)), Image.LANCZOS)
banner.paste(mark, (64, 130), mark)
face = font(40, "Bold")
d.multiline_text((64, 262), wrap(d, "Chalg‘ituvchi ilovalar vaqt tugamaguncha yopiq turadi", face, 500), font=face, fill=MUTED, spacing=10)
body = phone("home", 300)
banner.paste(body, (640, 60), body)
banner.save(ROOT / "store/feature-1024x500.png", optimize=True)
