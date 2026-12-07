# Implements: UI-001
# @req UI-001 — Draws the launcher icon files used by flutter_launcher_icons (run: python tool/make_icon.py).
from PIL import Image, ImageDraw, ImageFont
import os

OUT = os.path.join(os.path.dirname(__file__), '..', 'app', 'assets', 'icon')
S = 1024 * 2  # draw at 2x then shrink for smooth edges
GREEN = (27, 110, 60)
DARK = (15, 78, 41)


def bezier(p0, p1, p2, p3, n=60):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t ** 2
        d = t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def drop_points(w, scale, cx, cy):
    # Same shape as lib/core/app_logo.dart, scaled around the centre.
    def P(x, y):
        return (cx + (x - 0.5) * w * scale, cy + (y - 0.48) * w * scale)
    segs = [
        ((0.5, 0.04), (0.5, 0.04), (0.14, 0.42), (0.14, 0.62)),
        ((0.14, 0.62), (0.14, 0.82), (0.30, 0.92), (0.5, 0.92)),
        ((0.5, 0.92), (0.70, 0.92), (0.86, 0.82), (0.86, 0.62)),
        ((0.86, 0.62), (0.86, 0.42), (0.5, 0.04), (0.5, 0.04)),
    ]
    pts = []
    for s in segs:
        pts += bezier(*[P(*q) for q in s])
    return pts


def font(size):
    for f in ('arialbd.ttf', 'segoeuib.ttf', 'calibrib.ttf'):
        try:
            return ImageFont.truetype(os.path.join('C:/Windows/Fonts', f), size)
        except OSError:
            pass
    return ImageFont.load_default()


def draw_mark(img, scale, bg_ink=GREEN):
    d = ImageDraw.Draw(img)
    cx, cy = S / 2, S / 2
    d.polygon(drop_points(S, scale, cx, cy), fill=(255, 255, 255, 255))
    f = font(int(S * 0.30 * scale))
    d.text((cx, cy + (0.62 - 0.48) * S * scale), 'CR', font=f, fill=bg_ink + (255,), anchor='mm')


def gradient():
    img = Image.new('RGBA', (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            t = (x + y) / (2 * S)
            px[x, y] = tuple(int(GREEN[i] + (DARK[i] - GREEN[i]) * t) for i in range(3)) + (255,)
    return img


def save(img, name, size=1024):
    img.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))


os.makedirs(OUT, exist_ok=True)
# Full icon (iOS and legacy Android): gradient + big drop.
full = gradient()
draw_mark(full, 0.78)
save(full.convert('RGB'), 'icon.png')
# Adaptive foreground: transparent, drop inside the 66% safe zone.
fg = Image.new('RGBA', (S, S), (0, 0, 0, 0))
draw_mark(fg, 0.58)
save(fg, 'icon_foreground.png')
print('ok')
