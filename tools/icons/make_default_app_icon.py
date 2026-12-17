"""The default application icon a new project gets (source/ide/res/default-app.ico, linked into lumiStudio as
DEFAULTAPPICON): a beacon furnace (yeonjo) of Namsan (the codename is hanyang) on a blue tile (also the gat, Joseon's hat: default-app-gat.ico), every size drawn on its own (4x supersampled) so the small ones stay
sharp.

  python tools/icons/make_default_app_icon.py
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw

SIZES = [16, 20, 24, 32, 40, 48, 64, 128, 256]
OUT = Path(__file__).resolve().parents[2] / 'source' / 'ide' / 'res' / 'default-app.ico'

TOP = (59, 130, 246)
BOTTOM = (29, 78, 216)
GLOW = (251, 191, 36)


def tile(size):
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
    return image, big, scale


def draw_beacon(size):
    image, big, scale = tile(size)
    pen = ImageDraw.Draw(image)

    def at(x, y):
        return (big * x, big * y)

    # a beacon (bongsu) on Namsan, for the codename hanyang: stone furnaces (yeonjo) shaped like beehives, the fire in
    # the big one's mouth, red smoke going up; the small ones behind, paler
    ground = 0.90

    def span(half, t):
        # the width at the height t (0 foot .. 1 top): slightly tapering, then a round dome
        shoulder = 0.52
        if t <= shoulder:
            return half * (1 - 0.26 * t)
        edge = half * (1 - 0.26 * shoulder)
        return edge * (1 - ((t - shoulder) / (1 - shoulder)) ** 2) ** 0.5

    def furnace(centre_x, base_y, half, height, light, shade, course, bricks):
        left, right = [], []
        steps = 36
        for k in range(steps + 1):
            t = k / steps
            width = span(half, t)
            y = base_y - t * height
            left.append(at(centre_x - width, y))
            right.append(at(centre_x + width, y))
        pen.polygon(left + right[::-1], fill=light)
        # the right side in shade
        pen.polygon([at(centre_x + half * 0.02, base_y - height)] + right + [at(centre_x + half * 0.02, base_y)], fill=shade)
        if bricks:
            rows = max(4, round(height / course))
            for r in range(1, rows):
                t = r / rows
                y = base_y - t * height
                width = span(half, t)
                pen.line([at(centre_x - width, y), at(centre_x + width, y)], fill=(70, 76, 90, 255), width=max(1, round(big * 0.004)))
        return centre_x, base_y, half, height

    big_cx, big_half, big_height = 0.50, 0.25, 0.52
    furnace(big_cx, ground, big_half, big_height, (196, 200, 208, 255), (140, 146, 160, 255), 0.045, size >= 32)

    # the fire hole in the big one, and the fire in it
    hole_w, hole_h = 0.072, 0.18
    hole_top = ground - 0.33
    pen.rounded_rectangle([big * (big_cx - hole_w), big * hole_top, big * (big_cx + hole_w), big * (hole_top + hole_h)],
                          radius=big * hole_w * 0.9, fill=(28, 20, 22, 255))
    if size >= 24:
        flame = [at(big_cx, hole_top + 0.012), at(big_cx + 0.048, hole_top + 0.09), at(big_cx + 0.036, hole_top + hole_h - 0.012),
                 at(big_cx - 0.036, hole_top + hole_h - 0.012), at(big_cx - 0.048, hole_top + 0.09)]
        pen.polygon(flame, fill=(249, 115, 22, 255))
        core = [at(big_cx, hole_top + 0.05), at(big_cx + 0.022, hole_top + 0.10), at(big_cx + 0.016, hole_top + hole_h - 0.012),
                at(big_cx - 0.016, hole_top + hole_h - 0.012), at(big_cx - 0.022, hole_top + 0.10)]
        pen.polygon(core, fill=GLOW + (255,))
    else:
        pen.rectangle([big * (big_cx - hole_w * 0.5), big * (hole_top + 0.05), big * (big_cx + hole_w * 0.5), big * (hole_top + hole_h)],
                      fill=(251, 140, 36, 255))

    # the smoke: soft red puffs from the top, drifting to the right
    top_y = ground - big_height
    puffs = [(0.50, top_y - 0.09, 0.075), (0.58, top_y - 0.14, 0.082), (0.47, top_y - 0.20, 0.082), (0.60, top_y - 0.25, 0.090),
             (0.71, top_y - 0.23, 0.078), (0.50, top_y - 0.30, 0.064), (0.72, top_y - 0.31, 0.060)]
    smoke = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    spen = ImageDraw.Draw(smoke)
    for cx, cy, r in puffs:
        spen.ellipse([big * (cx - r), big * (cy - r), big * (cx + r), big * (cy + r)], fill=(238, 112, 112, 225))
    if size >= 32:
        for cx, cy, r in puffs:
            spen.ellipse([big * (cx - r * 0.6 - 0.014), big * (cy - r * 0.6 - 0.018), big * (cx + r * 0.6 - 0.014),
                          big * (cy + r * 0.6 - 0.018)], fill=(255, 168, 160, 190))
    image.alpha_composite(smoke)

    return image.resize((size, size), Image.LANCZOS)


def draw_gat(size):
    image, big, scale = tile(size)
    pen = ImageDraw.Draw(image)

    def at(x, y):
        return (big * x, big * y)

    # the gat (Joseon's hat): a very wide, flat brim (yangtae) and a tall crown (chongmozi) that is wider at the foot
    # than at its flat top, a band around the foot; black with a green cast, a fine mesh on the brim
    centre_x, brim_y = 0.5, 0.63
    brim_rx, brim_ry = (0.46, 0.125) if size >= 24 else (0.47, 0.13)
    foot_half, top_half = (0.150, 0.122) if size >= 24 else (0.16, 0.125)
    crown_top, foot_y = 0.215, brim_y + 0.012
    brim_dark, brim_light = (22, 28, 26, 255), (48, 60, 56, 255)
    crown_dark, crown_light = (28, 35, 32, 255), (72, 86, 80, 255)
    edge_dark = (8, 11, 10, 255)

    brim_box = [*at(centre_x - brim_rx, brim_y - brim_ry), *at(centre_x + brim_rx, brim_y + brim_ry)]
    # the brim: the edge's thickness, then the brim; its mesh from 64 px
    thick = 0.02 if size >= 32 else 0.011
    pen.ellipse([*at(centre_x - brim_rx, brim_y - brim_ry + thick), *at(centre_x + brim_rx, brim_y + brim_ry + thick)], fill=edge_dark)
    pen.ellipse(brim_box, fill=brim_dark)
    mesh = front_mesh = None
    if size >= 64:
        mesh = Image.new('RGBA', (big, big), (0, 0, 0, 0))
        lines = ImageDraw.Draw(mesh)
        step = big * 0.018
        for k in range(-int(big / step), int(big / step) * 2):
            x = k * step
            lines.line([(x, 0), (x + big, big)], fill=(110, 130, 120, 38), width=max(1, round(big * 0.003)))
            lines.line([(x + big, 0), (x, big)], fill=(110, 130, 120, 38), width=max(1, round(big * 0.003)))
        cut = Image.new('L', (big, big), 0)
        ImageDraw.Draw(cut).ellipse(brim_box, fill=255)
        image.paste(mesh, (0, 0), Image.composite(mesh.getchannel('A'), Image.new('L', (big, big), 0), cut))
        front = Image.new('L', (big, big), 0)
        ImageDraw.Draw(front).pieslice(brim_box, 0, 180, fill=255)
        front_mesh = Image.composite(mesh.getchannel('A'), Image.new('L', (big, big), 0), front)
        pen = ImageDraw.Draw(image)
    if size >= 32:
        pen.ellipse([*at(centre_x - brim_rx * 0.9, brim_y - brim_ry * 0.9), *at(centre_x + brim_rx * 0.9, brim_y + brim_ry * 0.9)],
                    outline=brim_light, width=max(1, round(big * 0.008)))

    # the crown: a cone with its flat top (a thin ellipse a shade lighter), the band over its foot
    pen.polygon([at(centre_x - foot_half, foot_y), at(centre_x - top_half, crown_top), at(centre_x + top_half, crown_top),
                 at(centre_x + foot_half, foot_y)], fill=crown_dark)
    top_ry = 0.028
    pen.ellipse([*at(centre_x - top_half, crown_top - top_ry), *at(centre_x + top_half, crown_top + top_ry)], fill=crown_light if size >= 24 else crown_dark)
    if size >= 24:
        pen.polygon([at(centre_x - foot_half * 0.8, foot_y - 0.02), at(centre_x - top_half * 0.82, crown_top + 0.02),
                     at(centre_x - top_half * 0.55, crown_top + 0.02), at(centre_x - foot_half * 0.52, foot_y - 0.02)], fill=(44, 56, 52, 255))
    band = 0.075
    pen.polygon([at(centre_x - foot_half, foot_y), at(centre_x - foot_half + 0.0045, foot_y - band),
                 at(centre_x + foot_half - 0.0045, foot_y - band), at(centre_x + foot_half, foot_y)], fill=edge_dark)
    if size >= 32:
        pen.line([at(centre_x - foot_half + 0.0045, foot_y - band), at(centre_x + foot_half - 0.0045, foot_y - band)],
                 fill=(60, 76, 70, 255), width=max(1, round(big * 0.006)))

    # the brim's front half over the crown's foot, its edge lit
    pen.pieslice(brim_box, 0, 180, fill=brim_dark)
    if size >= 64:
        image.paste(mesh, (0, 0), front_mesh)
        pen = ImageDraw.Draw(image)
    if size >= 32:
        pen.arc(brim_box, 8, 172, fill=(110, 128, 120, 255), width=max(1, round(big * 0.01)))

    return image.resize((size, size), Image.LANCZOS)


def beacon_span(half, t):
    # the furnace's width at the height t (0 foot .. 1 top): slightly tapering, then a round dome
    shoulder = 0.52
    if t <= shoulder:
        return half * (1 - 0.26 * t)
    return half * (1 - 0.26 * shoulder) * (1 - ((t - shoulder) / (1 - shoulder)) ** 2) ** 0.5


def draw_beacon_relief(size, plain=False):
    """The large sizes (and the splash, plain=True): the furnace in relief - courses of stones that follow the round wall, lit from the upper left,
    a shadow on the ground, the fire hole with depth and its light on the stone, smoke in rounded puffs."""
    import random
    import numpy as np
    from PIL import ImageFilter
    if plain:
        # no tile: the furnace on a transparent square (the splash picture's)
        scale = 4
        big = size * scale
        image = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    else:
        image, big, scale = tile(size)
    rnd = random.Random(7)
    ground, centre, half, height = 0.90, 0.5, 0.25, 0.52

    def px(value):
        return big * value

    def soft(layer, radius):
        return layer.filter(ImageFilter.GaussianBlur(big * radius))

    # the shadow on the ground and the slab the furnace stands on
    shadow = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse([px(centre - 0.28), px(ground - 0.012), px(centre + 0.40), px(ground + 0.05)], fill=(8, 20, 60, 150))
    image.alpha_composite(soft(shadow, 0.012))
    slab = ImageDraw.Draw(image)
    slab.rounded_rectangle([px(centre - 0.31), px(ground - 0.006), px(centre + 0.31), px(ground + 0.034)], radius=px(0.012), fill=(122, 128, 142, 255))
    slab.rounded_rectangle([px(centre - 0.31), px(ground - 0.006), px(centre + 0.31), px(ground + 0.012)], radius=px(0.012), fill=(176, 182, 194, 255))

    # the body's outline and its width on each row of pixels
    steps = 64
    left, right = [], []
    for k in range(steps + 1):
        t = k / steps
        w = beacon_span(half, t)
        y = ground - t * height
        left.append((px(centre - w), px(y)))
        right.append((px(centre + w), px(y)))
    mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(mask).polygon(left + right[::-1], fill=255)

    # the stones: rows of blocks, their joints at even angles round the wall (so they narrow toward the sides), each row
    # offset half a block from the one under it, its course curved (the wall seen from a little above)
    texture = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    td = ImageDraw.Draw(texture)
    rows = 15
    blocks = 9
    joint = (74, 80, 96, 255)
    sag = 0.010
    for r in range(rows):
        t0, t1 = r / rows, (r + 1) / rows
        for i in range(-1, blocks + 1):
            a0 = math.radians(-90 + 180 * (i + (0.5 if r % 2 else 0)) / blocks)
            a1 = math.radians(-90 + 180 * (i + 1 + (0.5 if r % 2 else 0)) / blocks)
            tone = rnd.uniform(-1, 1)
            colour = (190 + round(12 * tone), 194 + round(12 * tone), 202 + round(12 * tone), 255)
            quad = []
            for (t, a) in ((t0, a0), (t0, a1), (t1, a1), (t1, a0)):
                w = beacon_span(half, t)
                sx = centre + w * math.sin(a)
                curve = sag * math.cos(a)
                quad.append((px(sx), px(ground - t * height + curve)))
            td.polygon(quad, fill=colour, outline=joint)
    # the courses' lines a little stronger
    body = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    body.paste(texture, (0, 0), mask)

    # the light: from the upper left; the normal of a round wall from where a pixel is across it
    ys, xs = np.mgrid[0:big, 0:big].astype(np.float32)
    t_row = np.clip((px(ground) - ys) / px(height), 0, 1)
    w_row = np.array([beacon_span(half, float(t)) for t in np.linspace(0, 1, 1025)], dtype=np.float32)
    width = np.interp(t_row, np.linspace(0, 1, 1025), w_row) * big
    nx = np.clip((xs - px(centre)) / np.maximum(width, 1), -1, 1)
    nz = np.sqrt(1 - nx * nx)
    light = np.array([-0.55, 0.83], dtype=np.float32)
    diffuse = np.clip(nx * light[0] + nz * light[1], 0, 1)
    factor = 0.36 + 0.80 * diffuse
    factor *= 0.80 + 0.20 * np.clip(t_row * 3.0, 0, 1)          # darker toward the foot
    factor += 0.10 * np.clip((t_row - 0.7) / 0.3, 0, 1)         # the dome catches more light
    array = np.asarray(body).astype(np.float32)
    array[..., :3] = np.clip(array[..., :3] * factor[..., None], 0, 255)
    body = Image.fromarray(array.astype(np.uint8), 'RGBA')
    image.alpha_composite(body)

    # a soft light on the wall's left, the rim of the foot's shadow
    sheen = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(sheen).ellipse([px(centre - 0.20), px(ground - height * 0.9), px(centre - 0.09), px(ground - 0.10)], fill=(255, 255, 255, 60))
    sheen_masked = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    sheen_masked.paste(soft(sheen, 0.02), (0, 0), mask)
    image.alpha_composite(sheen_masked)

    # the fire hole: a lintel of stone round a deep opening, the fire's light on the stone beside it
    hole_w, hole_h, hole_top = 0.074, 0.19, ground - 0.335
    glow = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([px(centre - 0.16), px(hole_top - 0.02), px(centre + 0.16), px(hole_top + hole_h + 0.05)], fill=(255, 150, 40, 120))
    glow_masked = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    glow_masked.paste(soft(glow, 0.03), (0, 0), mask)
    image.alpha_composite(glow_masked)
    pen = ImageDraw.Draw(image)
    pen.rounded_rectangle([px(centre - hole_w - 0.014), px(hole_top - 0.014), px(centre + hole_w + 0.014), px(hole_top + hole_h + 0.004)],
                          radius=px(hole_w * 1.05), fill=(120, 126, 140, 255))
    pen.rounded_rectangle([px(centre - hole_w), px(hole_top), px(centre + hole_w), px(hole_top + hole_h)], radius=px(hole_w * 0.95), fill=(22, 14, 16, 255))
    inner = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    idr = ImageDraw.Draw(inner)
    # the fire: three tongues, its glow
    def tongue(width, top, bottom, colour):
        idr.polygon([(px(centre), px(top)), (px(centre + width * 0.75), px(top + (bottom - top) * 0.45)), (px(centre + width), px(bottom)),
                     (px(centre - width), px(bottom)), (px(centre - width * 0.75), px(top + (bottom - top) * 0.45))], fill=colour)
    base_y = hole_top + hole_h - 0.006
    tongue(hole_w * 0.80, hole_top + 0.012, base_y, (232, 84, 18, 255))
    tongue(hole_w * 0.62, hole_top + 0.040, base_y, (249, 130, 24, 255))
    tongue(hole_w * 0.36, hole_top + 0.085, base_y, (252, 198, 70, 255))
    tongue(hole_w * 0.18, hole_top + 0.125, base_y, (255, 240, 170, 255))
    inner_mask = Image.new('L', (big, big), 0)
    ImageDraw.Draw(inner_mask).rounded_rectangle([px(centre - hole_w), px(hole_top), px(centre + hole_w), px(hole_top + hole_h)], radius=px(hole_w * 0.95), fill=255)
    image.paste(inner, (0, 0), Image.composite(inner.getchannel('A'), Image.new('L', (big, big), 0), inner_mask))
    # the opening's top edge in shade, its sides a little
    edge = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(edge).rounded_rectangle([px(centre - hole_w), px(hole_top), px(centre + hole_w), px(hole_top + hole_h)], radius=px(hole_w * 0.95),
                                           outline=(10, 6, 8, 200), width=max(1, round(big * 0.008)))
    image.alpha_composite(edge)

    # the smoke: rounded puffs, each lit from the upper left, the upper ones paler and thinner
    top_y = ground - height
    # a plume: many overlapping puffs along a path that rises, drifts to the right and widens as it thins
    cloud_rnd = random.Random(11)
    puffs = []
    count = 46
    for k in range(count):
        t = k / (count - 1)
        spread = 0.018 + 0.060 * t
        cx = 0.50 + 0.17 * t ** 1.3 + cloud_rnd.uniform(-spread, spread)
        cy = top_y - 0.05 - 0.24 * t ** 0.9 + cloud_rnd.uniform(-spread, spread) * 0.8
        r = 0.048 + 0.058 * t ** 0.7 + cloud_rnd.uniform(-0.010, 0.014)
        cy = max(cy, 0.012 + r)
        puffs.append((cx, cy, r, t))
    # the farther (upper) first, the nearer over them
    puffs.sort(key=lambda puff: -puff[3])
    cloud = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    for cx, cy, r, t in puffs:
        radius = int(px(r))
        side = radius * 2 + 4
        gy, gx = np.mgrid[0:side, 0:side].astype(np.float32)
        u = (gx - side / 2) / radius
        v = (gy - side / 2) / radius
        d2 = u * u + v * v
        nzz = np.sqrt(np.clip(1 - d2, 0, 1))
        dot = np.clip(-0.5 * u - 0.55 * v + 0.67 * nzz, 0, 1)
        dark, pale = np.array([200, 80, 96], np.float32), np.array([255, 184, 176], np.float32)
        colour = dark[None, None, :] + (pale - dark)[None, None, :] * dot[..., None]
        # paler and thinner as it climbs; the edge falls off softly
        paleness = 0.38 * t
        colour = colour + (np.array([255, 214, 208], np.float32) - colour) * paleness
        edge = np.clip((1 - np.sqrt(d2)) * 3.2, 0, 1)
        alpha = 240 * (1 - 0.32 * t) * edge * (d2 <= 1)
        puff = Image.fromarray(np.dstack([colour, alpha]).astype(np.uint8), 'RGBA')
        cloud.alpha_composite(puff, (int(px(cx)) - side // 2, int(px(cy)) - side // 2))
    # a little blur: the puffs run into one cloud
    image.alpha_composite(cloud.filter(ImageFilter.GaussianBlur(big * 0.003)))

    return image.resize((size, size), Image.LANCZOS)


def draw_beacon_all(size):
    return draw_beacon_relief(size) if size >= 64 else draw_beacon(size)


DESIGNS = {
    # the default: a beacon furnace (yeonjo) of Namsan
    'default-app.ico': draw_beacon_all,
    # the other one kept: the gat; to use it, put it in bin as default.ico (a new project takes that one first)
    'default-app-gat.ico': draw_gat,
}


def main():
    sheet = Image.new('RGBA', (sum(SIZES) + 10 * len(SIZES), 256 * len(DESIGNS) + 10 * (len(DESIGNS) - 1)), (255, 255, 255, 255))
    for row, (name, draw) in enumerate(DESIGNS.items()):
        images = [draw(size) for size in SIZES]
        out = OUT.parent / name
        out.parent.mkdir(parents=True, exist_ok=True)
        images[-1].save(out, format='ICO', sizes=[(size, size) for size in SIZES], append_images=images[:-1])
        x = 0
        for image in images:
            sheet.paste(image, (x, row * 266), image)
            x += image.width + 10
        print(out, out.stat().st_size, 'bytes')
    return sheet


if __name__ == '__main__':
    import sys
    shot = main()
    if len(sys.argv) > 1:
        shot.save(sys.argv[1])
