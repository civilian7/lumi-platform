r'''gen-splash: lumiStudio's splash picture - Namsan and N Seoul Tower over the city at dusk, for the codename hanyang ->
res\splash-<scale>.png (linked as the SPLASHIMAGE<scale> resources; IdeSplash draws the one for the screen's scale, then the name, codename, build and the status
line over it - those change with the language and the start's steps, so they are not in the picture).
  python -I gen-splash.py
The splash is 560 x 320 DIPs; there is a picture of its size at each scale of the screen (100, 125, 150, 200, 300 %), so
it is drawn 1:1. They are drawn at six times and scaled down (smooth edges). The tower's shape is About's backdrop's (gen-about-backdrop.py), here
lit: its shaft shaded across, the observatory's windows aglow, the red light at its tip; Namsan in two tones with a rim,
far ridges behind it, the city's windows, a warm haze at the horizon, a few stars.
'''
import math
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
LOGICAL = (560, 320)
SCALES = (100, 125, 150, 200, 300)
OUT_SCALE = 3
SUPER = 2
S = OUT_SCALE * SUPER
W, H = LOGICAL[0] * S, LOGICAL[1] * S

FIELD_TOP, FIELD_BOTTOM = (22, 31, 46), (52, 72, 98)
FAR_RIDGE = (46, 62, 86)
HILL_TOP, HILL_BOTTOM = (72, 92, 120), (30, 42, 60)
HILL_RIM = (150, 170, 196)
CITY = (14, 22, 33)
TOWER = (214, 224, 236)
WARM = (255, 202, 104)
BEACON = (255, 70, 70)

TOWER_X = 450.0
CREST_Y = 201.0
BASE_Y = 266.0
CITY_BASE = 266.0

BLOCKS = [(300, 14, 18), (316, 10, 30), (328, 16, 22), (346, 12, 38), (360, 18, 26), (380, 10, 44), (392, 14, 30),
          (408, 20, 20), (430, 12, 34), (470, 16, 28), (488, 10, 40), (500, 18, 24), (520, 12, 36), (534, 14, 22),
          (548, 12, 30), (452, 16, 16)]


def hill(left, right, crest, base, rise, bottom=LOGICAL[1]):
    """a smooth hill from left to right, its top rise over base at crest; closed along the bottom (logical units)"""
    points = [(left, bottom)]
    for step in range(161):
        x = left + (right - left) * step / 160
        span = crest - left if x < crest else right - crest
        along = min(1.0, abs(x - crest) / span)
        points.append((x, base - rise * (0.5 + 0.5 * math.cos(math.pi * along))))
    points.append((right, bottom))
    return points


def scaled(points):
    return [(x * S, y * S) for x, y in points]


def mask_of(draw_it):
    mask = Image.new('L', (W, H), 0)
    draw_it(ImageDraw.Draw(mask))
    return mask


def over(image, mask, colour, alpha=1.0):
    solid = Image.new('RGBA', (W, H), colour + (255,))
    solid.putalpha(mask.point(lambda v: round(v * alpha)))
    image.alpha_composite(solid)


def glow(image, cx, cy, radius, colour, strength):
    part = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(part).ellipse([S * (cx - radius), S * (cy - radius), S * (cx + radius), S * (cy + radius)],
                                 fill=colour + (round(255 * strength),))
    image.alpha_composite(part.filter(ImageFilter.GaussianBlur(S * radius * 0.5)))


def main():
    rnd = random.Random(5)
    image = Image.new('RGBA', (W, H))
    pen = ImageDraw.Draw(image)
    for y in range(H):
        t = y / (H - 1)
        pen.line([(0, y), (W, y)], fill=tuple(round(a + (b - a) * t ** 0.9) for a, b in zip(FIELD_TOP, FIELD_BOTTOM)) + (255,))

    # a few stars high in the sky, a warm haze low at the horizon behind the hill
    for _ in range(46):
        x, y = rnd.uniform(0, 560), rnd.uniform(0, 120) ** 1.0
        r = rnd.choice((0.4, 0.5, 0.6, 0.8))
        shade = rnd.randint(150, 230)
        pen.ellipse([S * (x - r), S * (y - r), S * (x + r), S * (y + r)], fill=(shade, shade, 240, rnd.randint(70, 150)))
    haze = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(haze).ellipse([S * 190, S * 196, S * 700, S * 290], fill=(255, 150, 80, 80))
    image.alpha_composite(haze.filter(ImageFilter.GaussianBlur(S * 22)))

    # the far ridges, pale, at the left and behind Namsan
    over(image, mask_of(lambda d: d.polygon(scaled(hill(-70, 330, 90, 266, 56)), fill=255)), FAR_RIDGE, 0.55)
    over(image, mask_of(lambda d: d.polygon(scaled(hill(120, 420, 270, 266, 38)), fill=255)), FAR_RIDGE, 0.7)

    # Namsan: lighter on top, darker toward the bottom; a thin rim light along its crest
    namsan = mask_of(lambda d: d.polygon(scaled(hill(250, 700, TOWER_X, BASE_Y, BASE_Y - CREST_Y)), fill=255))
    ramp = np.linspace(0, 1, H, dtype=np.float32)[:, None]
    top = np.array(HILL_TOP, np.float32)
    bottom = np.array(HILL_BOTTOM, np.float32)
    colours = (top[None, None, :] + (bottom - top)[None, None, :] * np.clip((ramp - CREST_Y / 320) * 2.2, 0, 1)[..., None])
    colours = np.repeat(colours, W, axis=1)
    hill_image = Image.fromarray(np.dstack([colours, np.full((H, W), 255, np.float32)]).astype(np.uint8), 'RGBA')
    hill_image.putalpha(namsan)
    image.alpha_composite(hill_image)
    rim = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(rim).line(scaled(hill(250, 700, TOWER_X, BASE_Y, BASE_Y - CREST_Y)[1:-1]), fill=HILL_RIM + (110,), width=round(S * 0.9))
    image.alpha_composite(rim)

    # the tower, in its own frame: x across from its axis, y down from the antenna's tip (0) to its foot (100)
    foot = CREST_Y + 1
    step = 142.0 / 100

    def at(x, y):
        return ((TOWER_X + x * step) * S, (foot - (100 - y) * step) * S)

    def taper(draw, top_half, bottom_half, top, bottom):
        draw.polygon([at(-bottom_half, bottom), at(bottom_half, bottom), at(top_half, top), at(-top_half, top)], fill=255)

    def band(draw, half, top, bottom, radius=0.0):
        box = [*at(-half, top), *at(half, bottom)]
        if radius:
            draw.rounded_rectangle(box, radius=radius * step * S, fill=255)
        else:
            draw.rectangle(box, fill=255)

    def body(d):
        taper(d, 5.2, 6.4, 95, 100)
        band(d, 3.4, 92, 95)
        taper(d, 1.5, 2.3, 50, 92)
        band(d, 5.2, 41, 50, 0.6)
        taper(d, 3.6, 4.4, 37.6, 41)
        band(d, 4.2, 39, 39.8)
        taper(d, 1.6, 2.6, 34.5, 37.6)
        band(d, 0.9, 19, 34.5)
        band(d, 1.7, 18, 19.2)
        taper(d, 0.25, 0.55, 1, 18)
        band(d, 1.1, 9, 9.8)

    tower_mask = mask_of(body)
    # shaded across (the left lit, the right in shadow), and darker toward the foot
    xs = np.arange(W, dtype=np.float32)[None, :]
    across = np.clip((xs - at(-6.5, 0)[0]) / (at(6.5, 0)[0] - at(-6.5, 0)[0]), 0, 1)
    ys = np.arange(H, dtype=np.float32)[:, None]
    shade = (1.0 - 0.42 * across) * (1.0 - 0.18 * np.clip((ys / S - 120) / 90, 0, 1))
    tower_colour = np.array(TOWER, np.float32)[None, None, :] * shade[..., None]
    tower_image = Image.fromarray(np.dstack([tower_colour, np.full((H, W), 255, np.float32)]).astype(np.uint8), 'RGBA')
    tower_image.putalpha(tower_mask)
    # the observatory's windows aglow between its rims, and their light on the air
    windows = mask_of(lambda d: (band(d, 5.0, 42.6, 44.7), band(d, 5.0, 46.6, 48.4)))
    glow(image, TOWER_X, foot - (100 - 45.6) * step, 11, WARM, 0.35)
    image.alpha_composite(tower_image)
    over(image, windows, WARM, 0.95)
    over(image, mask_of(lambda d: band(d, 5.1, 44.7, 46.6)), (120, 132, 150), 0.9)
    # the lamp at the antenna's tip
    tip = at(0, 1.5)
    glow(image, tip[0] / S, tip[1] / S, 7, BEACON, 0.75)
    glow(image, tip[0] / S, tip[1] / S, 2.2, (255, 190, 190), 0.9)

    # the ground: dark across the bottom (under the texts too), the city's blocks on it at the right, windows lit here and there
    base = mask_of(lambda d: d.rectangle([0, S * CITY_BASE, W, H], fill=255))
    over(image, base, CITY, 1.0)
    for left, wide, tall in BLOCKS:
        block = mask_of(lambda d, l=left, w=wide, t=tall: d.rectangle([S * l, S * (CITY_BASE - t), S * (l + w), S * CITY_BASE], fill=255))
        over(image, block, CITY, 1.0)
        rows = int(tall // 5)
        columns = max(1, int(wide // 5))
        for row in range(rows):
            for column in range(columns):
                if rnd.random() < 0.32:
                    wx = left + 2 + column * 5
                    wy = CITY_BASE - tall + 2.5 + row * 5
                    shade_w = rnd.choice(((255, 205, 120), (255, 224, 160), (255, 184, 96)))
                    pen = ImageDraw.Draw(image)
                    pen.rectangle([S * wx, S * wy, S * (wx + 2.0), S * (wy + 2.2)], fill=shade_w + (rnd.randint(130, 230),))

    # one picture for each scale of the screen: the window's own size at that scale (no resampling at run time)
    for percent in SCALES:
        size = (round(LOGICAL[0] * percent / 100), round(LOGICAL[1] * percent / 100))
        result = image.resize(size, Image.LANCZOS).convert('RGB')
        out = HERE.parent / 'res' / ('splash-%d.png' % percent)
        result.save(out, optimize=True)
        print(out, out.stat().st_size, 'bytes', result.size)

if __name__ == '__main__':
    main()
