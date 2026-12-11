"""Explorer's icons of the file types lumiStudio opens (Tools > Options > IDE Environment): a page with a coloured
band, the type's short name on it from 32 px up. Written to source/ide/res/filetype-<name>.ico and linked into
lumiStudio as ICON 101.. (lumiStudio.rc), named by FileAssociations (IdeSettings) as "lumiStudio.exe",-<id>.

  python tools/icons/make_file_type_icons.py [preview.png]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]
RES = Path(__file__).resolve().parents[2] / 'source' / 'ide' / 'res'
FONT = 'C:/Windows/Fonts/segoeuib.ttf'

# name (file), label, band colour - in the order of FileAssociations (resource ids 101..)
TYPES = [
    ('project', 'PROJ', (37, 99, 235)),
    ('group', 'GRP', (79, 70, 229)),
    ('program', 'FPR', (22, 163, 74)),
    ('package', 'FPK', (217, 119, 6)),
    ('unit', 'PAS', (8, 145, 178)),
    ('form', 'FORM', (147, 51, 234)),
]

PAPER = (255, 255, 255, 255)
EDGE = (120, 128, 140, 255)
FOLD = (226, 230, 236, 255)


def draw(size, label, colour):
    scale = 4
    big = size * scale
    image = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)

    # the page: a sheet with its top right corner folded
    left, top, right, bottom = big * 0.16, big * 0.04, big * 0.84, big * 0.96
    fold = big * 0.20
    stroke = max(scale, round(big * 0.03))
    outline = [(left, top), (right - fold, top), (right, top + fold), (right, bottom), (left, bottom)]
    pen.polygon(outline, fill=PAPER, outline=EDGE, width=stroke)
    pen.polygon([(right - fold, top), (right - fold, top + fold), (right, top + fold)], fill=FOLD, outline=EDGE,
                width=stroke)

    # the band: the type's colour across the page's lower part (out past the page's left edge from 32 px up)
    band_top = big * (0.52 if size >= 32 else 0.50)
    band_left = big * (0.04 if size >= 32 else 0.16)
    pen.rounded_rectangle([band_left, band_top, right, band_top + big * (0.30 if size >= 32 else 0.46)],
                          radius=big * 0.05, fill=colour + (255,))

    if size >= 32:
        font = ImageFont.truetype(FONT, round(big * (0.20 if len(label) <= 3 else 0.165)))
        box = pen.textbbox((0, 0), label, font=font)
        width, height = box[2] - box[0], box[3] - box[1]
        x = band_left + (right - band_left - width) / 2 - box[0]
        y = band_top + (big * 0.30 - height) / 2 - box[1]
        pen.text((x, y), label, font=font, fill=(255, 255, 255, 255))
    else:
        # lines of text on the page above the band
        line = max(scale, round(big * 0.06))
        for row in range(2):
            y = big * 0.22 + row * big * 0.13
            pen.rectangle([left + big * 0.10, y, right - big * 0.16, y + line], fill=(170, 176, 186, 255))

    return image.resize((size, size), Image.LANCZOS)


def main():
    RES.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, label, colour in TYPES:
        images = [draw(size, label, colour) for size in SIZES]
        target = RES / ('filetype-' + name + '.ico')
        images[-1].save(target, format='ICO', sizes=[(s, s) for s in SIZES], append_images=images[:-1])
        print(target.name, target.stat().st_size, 'bytes')
        rows.append(images)
    if len(sys.argv) > 1:
        shown = [16, 24, 32, 48, 256]
        sheet = Image.new('RGBA', (sum(shown) + 12 * len(shown), 260 * len(rows)), (243, 243, 243, 255))
        for row, images in enumerate(rows):
            x = 0
            for image in images:
                if image.width in shown:
                    sheet.paste(image, (x, row * 260), image)
                    x += image.width + 12
        sheet.save(sys.argv[1])


if __name__ == '__main__':
    main()
