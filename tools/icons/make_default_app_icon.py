"""The default application icon a new project gets (source/ide/res/default-app.ico, linked into lumiStudio as
DEFAULTAPPICON): a window on a blue tile, every size drawn on its own (4x supersampled) so the small ones stay
sharp.

  python tools/icons/make_default_app_icon.py
"""
from pathlib import Path
from PIL import Image, ImageDraw

SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]
OUT = Path(__file__).resolve().parents[2] / 'source' / 'ide' / 'res' / 'default-app.ico'

TOP = (59, 130, 246)
BOTTOM = (29, 78, 216)
GLOW = (251, 191, 36)


def draw(size):
    scale = 4
    big = size * scale
    image = Image.new('RGBA', (big, big), (0, 0, 0, 0))

    # the tile: a rounded square, top-to-bottom gradient
    gradient = Image.new('RGBA', (big, big))
    pen = ImageDraw.Draw(gradient)
    for y in range(big):
        t = y / (big - 1)
        pen.line([(0, y), (big, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)) + (255,))
    mask = Image.new('L', (big, big), 0)
    inset = round(big * (0.02 if size >= 32 else 0.0))
    ImageDraw.Draw(mask).rounded_rectangle([inset, inset, big - 1 - inset, big - 1 - inset],
                                           radius=round(big * 0.22), fill=255)
    image.paste(gradient, (0, 0), mask)

    # the window: title bar and a frame, white
    pen = ImageDraw.Draw(image)
    left, top, right, bottom = big * 0.20, big * 0.25, big * 0.80, big * 0.76
    stroke = max(scale * 1.6, big * 0.055)
    radius = big * 0.06
    pen.rounded_rectangle([left, top, right, bottom], radius=radius, outline=(255, 255, 255, 255),
                          width=round(stroke))
    pen.rounded_rectangle([left, top, right, top + big * 0.14], radius=radius, fill=(255, 255, 255, 255))

    # the light (lumi): a dot in the title bar, from 24 px up; content lines from 32 px up
    if size >= 24:
        r = big * 0.035
        cx, cy = right - big * 0.08, top + big * 0.07
        pen.ellipse([cx - r, cy - r, cx + r, cy + r], fill=GLOW + (255,))
    if size >= 32:
        line = max(scale * 1.2, big * 0.035)
        for i, width in enumerate((0.36, 0.26)):
            y = top + big * 0.27 + i * big * 0.11
            pen.rounded_rectangle([left + big * 0.09, y, left + big * (0.09 + width), y + line],
                                  radius=line / 2, fill=(255, 255, 255, 220))

    return image.resize((size, size), Image.LANCZOS)


def main():
    images = [draw(size) for size in SIZES]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    images[-1].save(OUT, format='ICO', sizes=[(s, s) for s in SIZES], append_images=images[:-1])
    preview = Image.new('RGBA', (sum(SIZES) + 10 * len(SIZES), 256), (255, 255, 255, 255))
    x = 0
    for image in images:
        preview.paste(image, (x, 0), image)
        x += image.width + 10
    print(OUT, OUT.stat().st_size, 'bytes')
    return preview


if __name__ == '__main__':
    import sys
    shot = main()
    if len(sys.argv) > 1:
        shot.save(sys.argv[1])
