import math
import importlib.util
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

A = Path('/Users/macminim4/.gemini/antigravity/brain/3fccce48-d260-40e5-8b7d-7eee01c1f1a3')
R = Path('/Volumes/Mac mini Archive/source_code/BeatLab')
spec = importlib.util.spec_from_file_location('prior', A / 'scratch/drum05/compose_design_gate.py')
old = importlib.util.module_from_spec(spec)
spec.loader.exec_module(old)

W, H = 1206, 2622
CY = (44, 214, 226)
OR = (255, 134, 64)
GOLD = (255, 224, 136)
D = R / 'docs/design/drum05-mockups'
D.mkdir(parents=True, exist_ok=True)
font = old.load_font

# Exact 1:1 aspect-ratio positions verified for BOTH rest AND 1.32x + 20% vertical lift peak bounds!
members = [
    ('pterodactyl', 'BandPterodactyl', 1, 288, 960, 310),
    ('brachiosaurus', 'BandBrachiosaurus', 3, 945, 985, 355),
    ('triceratops', 'BandTriceratops', 0, 226, 1235, 350),
    ('ankylosaurus', 'BandAnkylosaurus', 2, 950, 1235, 312),
]


def rgba(c, a=255):
    return (*c, a)


def text(d, xy, s, size=38, fill=(255, 250, 231, 255), anchor='mm', bold=True, stroke=0):
    d.text(xy, s, font=font(size, bold), fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=(20, 16, 26, 230))


def pill(d, box, fill, outline=None, width=2):
    d.rounded_rectangle(box, radius=(box[3] - box[1]) // 2, fill=fill, outline=outline, width=width)


def layer():
    return Image.new('RGBA', (W, H), (0, 0, 0, 0))


def bg(scale=2.28, y=340):
    im = Image.open(A / 'beatlab_forest_concert_treehouse_bg_1796879347818.jpg').convert('RGB')
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.Resampling.LANCZOS)
    x = (im.width - W) // 2
    crop_h = min(H, im.height - y)
    crop = im.crop((x, y, x + W, y + crop_h)).convert('RGBA')
    if crop_h >= H:
        return crop
    # Seamless vertical twilight gradient extension (ZERO visible horizontal seam!)
    base = Image.new('RGBA', (W, H), (10, 22, 32, 255))
    # Sample average RGB of the bottom strip for smooth color continuation
    strip = crop.crop((0, max(0, crop_h - 40), W, crop_h)).resize((1, 1), Image.Resampling.BILINEAR).getpixel((0, 0))
    bd = ImageDraw.Draw(base)
    for yy in range(max(0, crop_h - 140), H):
        t = max(0.0, min(1.0, (yy - (crop_h - 140)) / max(1, H - (crop_h - 140))))
        r = int(strip[0] * (1 - t) + 9 * t)
        g = int(strip[1] * (1 - t) + 21 * t)
        b = int(strip[2] * (1 - t) + 32 * t)
        bd.line((0, yy, W, yy), fill=(r, g, b, 255))
    # Feather bottom 160px of crop alpha smoothly into the gradient
    fade = 160
    alpha = Image.new('L', (W, crop_h), 255)
    ad = ImageDraw.Draw(alpha)
    for dy in range(fade):
        yy = crop_h - fade + dy
        if yy >= 0:
            ad.line((0, yy, W, yy), fill=int(255 * (1.0 - dy / fade) ** 1.2))
    crop.putalpha(alpha)
    base.alpha_composite(crop, (0, 0))
    return base


def scrim(im, height=385, max_alpha=225):
    o = layer()
    d = ImageDraw.Draw(o)
    for y in range(height):
        a = round(max_alpha * (1.0 - y / height) ** 1.15)
        d.line((0, y, W, y), fill=(8, 12, 28, a))
    im.alpha_composite(o)


def member_sprite(item, joined):
    return old.composite_band_member(item[0], item[1], joined, (255, 206, 120) if joined else (24, 34, 68))


def natural_dims(sprite, h):
    """Strictly preserve 1:1 natural aspect ratio — NEVER horizontally squash!"""
    return round(sprite.width * h / sprite.height), h


def check_bounds():
    print('Dynamic peak bounds (1:1 aspect ratio): member | rest bbox | peak bbox | rest margins L/R/top | peak margins L/R/top')
    for item in members:
        s = member_sprite(item, True)
        _, _, _, cx, fy, h = item
        w, h = natural_dims(s, h)
        pw, ph = round(w * 1.32), round(h * 1.32)
        lift = round(0.20 * h)
        rest = (cx - w // 2, fy - h, cx - w // 2 + w, fy)
        peak = (cx - pw // 2, fy - lift - ph, cx - pw // 2 + pw, fy - lift)
        for b in (rest, peak):
            assert b[0] >= 12 and b[2] <= W - 12 and b[1] >= 340, (item[0], b)
        print(f'{item[0]:13} | {rest} | {peak} | {rest[0]}/{W - rest[2]}/{rest[1] - 340} | {peak[0]}/{W - peak[2]}/{peak[1] - 340}')


def put(im, s, cx, fy, w, h, joined=True):
    sh = layer()
    d = ImageDraw.Draw(sh)
    d.ellipse((cx - w * 0.38, fy - 16, cx + w * 0.38, fy + 24), fill=(10, 10, 20, 155 if joined else 110))
    sh = sh.filter(ImageFilter.GaussianBlur(16))
    im.alpha_composite(sh)
    if joined:
        gl = layer()
        ImageDraw.Draw(gl).ellipse((cx - w * 0.36, fy - 16, cx + w * 0.36, fy + 18), fill=(255, 206, 108, 68))
        im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(18)))
    im.alpha_composite(s.resize((int(w), int(h)), Image.Resampling.LANCZOS), (round(cx - w / 2), round(fy - h)))


def draw_wooden_mini_drums(im, cx, y_base, scale_f=1.0):
    """Mini stage drums in front of Hero dino matching Direction A carved wooden rim aesthetic."""
    o = layer()
    d = ImageDraw.Draw(o)
    for side, col in [(-1, CY), (1, OR)]:
        dx = cx + int(side * 130 * scale_f)
        dw = int(118 * scale_f)
        dh = int(76 * scale_f)
        dark = tuple(max(0, int(c * 0.68)) for c in col)
        # shadow
        d.ellipse([dx - dw // 2 - 8, y_base - 8, dx + dw // 2 + 8, y_base + 22], fill=(10, 12, 20, 125))
        # barrel body with subtle side shading
        d.rounded_rectangle([dx - dw // 2, y_base - dh, dx + dw // 2, y_base + 6], radius=18, fill=col, outline=(28, 20, 18, 240), width=5)
        d.rectangle([dx - dw // 2 + 5, y_base - dh + 16, dx - dw // 2 + 24, y_base - 4], fill=dark)
        d.rectangle([dx + dw // 2 - 24, y_base - dh + 16, dx + dw // 2 - 5, y_base - 4], fill=dark)
        # brass stave rivets
        for sx in (-int(dw * 0.24), int(dw * 0.24)):
            d.line([(dx + sx, y_base - dh + 18), (dx + sx, y_base - 4)], fill=(224, 182, 108, 220), width=4)
        # carved wooden top rim + cream leather head
        d.ellipse([dx - dw // 2 - 6, y_base - dh - 20, dx + dw // 2 + 6, y_base - dh + 24], fill=(142, 86, 44, 255), outline=(28, 20, 18, 240), width=5)
        d.ellipse([dx - dw // 2 + 6, y_base - dh - 12, dx + dw // 2 - 6, y_base - dh + 16], fill=(254, 245, 218, 255), outline=(196, 134, 78, 255), width=4)
        d.ellipse([dx - dw // 2 + 20, y_base - dh - 5, dx + dw // 2 - 20, y_base - dh + 9], outline=(*col, 150), width=3)
    im.alpha_composite(o)


def band(im, joined, pop=False, hero_happy=True):
    for item in members:
        is_j = item[2] in joined
        s = member_sprite(item, is_j)
        _, _, _, cx, fy, h = item
        w, h = natural_dims(s, h)
        if pop and item[2] == 2:
            w, h = round(w * 1.24), round(h * 1.24)
            fy -= 55
            assert cx - w // 2 >= 12 and cx - w // 2 + w <= W - 12 and fy - h >= 340
            # Golden radiant glow + crisp celebration burst behind Ankylosaurus
            gl = layer()
            ImageDraw.Draw(gl).ellipse((cx - w * 0.62, fy - h * 0.96, cx + w * 0.62, fy + h * 0.08), fill=(255, 204, 88, 95))
            im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(28)))
            o = layer()
            d = ImageDraw.Draw(o)
            for k in range(14):
                a = k * math.tau / 14
                r1 = 0.56 if k % 2 == 0 else 0.62
                r2 = r1 + 0.14
                d.line(
                    (cx + math.cos(a) * w * r1, fy - h * 0.48 + math.sin(a) * h * r1,
                     cx + math.cos(a) * w * r2, fy - h * 0.48 + math.sin(a) * h * r2),
                    fill=(255, 224, 118, 235), width=6
                )
            for k in range(6):
                a = k * math.tau / 6 + 0.25
                nx = cx + math.cos(a) * w * 0.66
                ny = fy - h * 0.50 + math.sin(a) * h * 0.62
                if k % 2 == 0:
                    text(d, (nx, ny), '♪', 38, rgba(GOLD), stroke=2)
                else:
                    d.ellipse((nx - 7, ny - 7, nx + 7, ny + 7), fill=rgba(GOLD))
            im.alpha_composite(o)
        put(im, s, cx, fy, w, h, is_j)

    hero = old.composite_hero_dino(hero_happy)
    hw, hh = natural_dims(hero, 465)
    put(im, hero, 603, 1245, hw, hh, True)
    draw_wooden_mini_drums(im, 603, 1233, 465 / 390.0)


def hud(im, joined, cue, hits, progress):
    o = layer()
    d = ImageDraw.Draw(o)
    text(d, (46, 174), '第 3 關 · 森林音樂會', 44, anchor='lm', stroke=2)
    for x, t in [(1048, 'Ⅱ'), (1144, '×')]:
        d.ellipse((x - 37, 137, x + 37, 211), fill=(12, 18, 34, 195), outline=(255, 244, 204, 160), width=2)
        text(d, (x, 174), t, 42)
    pill(d, (42, 222, 362, 283), (48, 35, 18, 205), (255, 220, 118, 200), 2)
    text(d, (66, 252), f'森林樂團 {len(joined)}/4', 34, rgba(GOLD), anchor='lm')
    for k in range(4):
        fill_c = (255, 214, 99, 255) if k < len(joined) else (255, 255, 255, 70)
        d.ellipse((382 + k * 29, 245, 398 + k * 29, 261), fill=fill_c, outline=(255, 224, 130, 190), width=2)
    # Soft dark glass backing behind cue text so it stays crisp over glowing canopy
    tb = d.textbbox((0, 0), cue, font=font(31, True))
    cw = tb[2] - tb[0]
    pill(d, (506, 226, 548 + cw, 279), (12, 18, 34, 150), (255, 242, 200, 75), 1)
    text(d, (527, 252), cue, 31, (255, 252, 240, 255), anchor='lm')

    text(d, (47, 316), hits, 29, (238, 242, 248, 230), anchor='lm', bold=False)
    d.rounded_rectangle((256, 308, 964, 320), radius=6, fill=(255, 255, 255, 72))
    d.rounded_rectangle((256, 308, 256 + int(708 * progress), 320), radius=6, fill=rgba(GOLD))
    text(d, (1158, 316), '60 BPM', 29, (238, 242, 248, 230), anchor='rm', bold=False)
    im.alpha_composite(o)


def note(d, x, y, t, col):
    rx = round(39 + 50 * t)
    ry = round(21 + 26 * t)
    for n, c in [(8, (18, 17, 26, 255)), (3, (255, 255, 255, 255)), (-4, rgba(col)), (-16, (255, 244, 215, 255))]:
        d.ellipse((x - rx - n, y - ry - n, x + rx + n, y + ry + n), fill=c)
    d.ellipse((x - rx * 0.42, y - ry * 0.55, x - rx * 0.03, y - ry * 0.25), fill=(255, 255, 255, 255))


def highway(im, notes):
    o = layer()
    d = ImageDraw.Draw(o)
    top, bottom = 1335, 2240
    # Dual-color perspective lane wash: Cyan Left, Warm Orange Right
    d.polygon([(318, top), (603, top), (603, bottom), (70, bottom)], fill=(22, 152, 172, 82))
    d.polygon([(603, top), (888, top), (1136, bottom), (603, bottom)], fill=(192, 82, 28, 82))

    # Glowing perspective outer rails + starlight gold divider
    g = layer()
    gd = ImageDraw.Draw(g)
    for a, b, c in [((318, top), (70, bottom), CY), ((888, top), (1136, bottom), OR), ((603, top), (603, bottom), GOLD)]:
        gd.line((a, b), fill=rgba(c, 195), width=18)
    o.alpha_composite(g.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(o)
    for a, b, c in [((318, top), (70, bottom), CY), ((888, top), (1136, bottom), OR), ((603, top), (603, bottom), GOLD)]:
        d.line((a, b), fill=rgba(c, 220), width=4)

    # Subtle perspective direction chevrons matching each lane color
    for t in [0.16, 0.32, 0.49, 0.67, 0.84]:
        y = round(top + (bottom - top) * t)
        left = 318 + (70 - 318) * t
        right = 888 + (1136 - 888) * t
        for x, c in [((left + 603) / 2, CY), ((right + 603) / 2, OR)]:
            d.line((x - 34 * t - 12, y - 8, x, y + 8, x + 34 * t + 12, y - 8), fill=rgba(c, 148), width=4)

    # Softly feather top 65px of highway so it emerges organically from the grass meadow
    alpha = o.getchannel('A')
    ad = ImageDraw.Draw(alpha)
    for dy in range(65):
        yy = top + dy
        factor = (dy / 65.0) ** 1.1
        row = alpha.crop((0, yy, W, yy + 1)).point(lambda p: int(p * factor))
        alpha.paste(row, (0, yy))
    o.putalpha(alpha)

    # Draw incoming notes (t < 1.0) on top of feathered runway
    n_layer = layer()
    nd = ImageDraw.Draw(n_layer)
    for side, t in notes:
        if t < 1.0:
            edge = (318 + (70 - 318) * t) if side == 0 else (888 + (1136 - 888) * t)
            x = round((603 + edge) / 2)
            y = round(top + (bottom - top) * t)
            note(nd, x, y, t, CY if side == 0 else OR)
    o.alpha_composite(n_layer)
    im.alpha_composite(o)


def drums(im, hit=False):
    # Smooth luminous golden hit shockwave (ZERO wagon-wheel spokes!)
    if hit:
        rx = 870
        y = 2240
        bloom = layer()
        bd = ImageDraw.Draw(bloom)
        bd.ellipse((rx - 255, y - 132, rx + 255, y + 132), fill=(255, 210, 88, 95))
        im.alpha_composite(bloom.filter(ImageFilter.GaussianBlur(24)))

        rings = layer()
        rd = ImageDraw.Draw(rings)
        rd.ellipse((rx - 224, y - 114, rx + 224, y + 114), outline=(255, 226, 118, 220), width=11)
        rd.ellipse((rx - 268, y - 136, rx + 268, y + 136), outline=(255, 218, 102, 125), width=6)
        im.alpha_composite(rings.filter(ImageFilter.GaussianBlur(4)))

        sp = layer()
        sd = ImageDraw.Draw(sp)
        for k in range(10):
            a = k * math.tau / 10 + 0.18
            sx = rx + math.cos(a) * (242 if k % 2 == 0 else 276)
            sy = y + math.sin(a) * (122 if k % 2 == 0 else 140)
            r = 8 if k % 2 == 0 else 5
            sd.ellipse((sx - r, sy - r, sx + r, sy + r), fill=(255, 238, 165, 240))
        im.alpha_composite(sp)

    o = layer()
    d = ImageDraw.Draw(o)
    for cx, col, letter in [(336, CY, '左'), (870, OR, '右')]:
        x0, x1 = cx - 186, cx + 186
        y = 2240
        # Grounding shadow beneath drum
        sh = layer()
        ImageDraw.Draw(sh).ellipse((x0 - 18, y + 138, x1 + 18, y + 216), fill=(6, 10, 18, 185))
        im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(16)))

        # Direction A sculpted cylindrical barrel shell
        d.rounded_rectangle((x0, y - 15, x1, y + 190), radius=58, fill=rgba(col), outline=(30, 20, 18, 255), width=8)
        for i in range(12):
            x = x0 + 10 + i * 30
            shade = abs((x - cx) / 186)
            d.rectangle(
                (x, y + 20, x + 28, y + 170),
                fill=(int(col[0] * (1 - 0.36 * shade)), int(col[1] * (1 - 0.36 * shade)), int(col[2] * (1 - 0.36 * shade)), 255)
            )
        # Re-stroke rounded outer outline cleanly over stave bands
        d.rounded_rectangle((x0, y - 15, x1, y + 190), radius=58, outline=(30, 20, 18, 255), width=8)

        # Warm brass stave straps & rivets
        for dx in [-125, -65, 65, 125]:
            d.line((cx + dx, y + 30, cx + dx, y + 165), fill=(220, 174, 98, 255), width=7)
            for yy in [y + 38, y + 154]:
                d.ellipse((cx + dx - 6, yy - 6, cx + dx + 6, yy + 6), fill=(255, 232, 160, 255), outline=(30, 20, 18, 220), width=2)

        # Direction A thick carved wooden top rim
        d.ellipse((x0 - 5, y - 101, x1 + 5, y + 101), fill=(138, 82, 42, 255), outline=(30, 20, 18, 255), width=8)
        d.ellipse((x0 + 8, y - 90, x1 - 8, y + 84), fill=(196, 134, 78, 255), outline=(238, 183, 111, 255), width=4)

        # Warm cream leather drumhead + unmistakable color-coded Hit Target Ring
        d.ellipse((x0 + 23, y - 78, x1 - 23, y + 70), fill=(255, 245, 214, 255), outline=(78, 48, 29, 255), width=5)
        d.ellipse((cx - 114, y - 56, cx + 114, y + 48), outline=rgba(col), width=11)
        d.ellipse((cx - 108, y - 52, cx + 108, y + 44), outline=(255, 255, 244, 235), width=3)
        d.ellipse((cx - 82, y - 54, cx + 22, y - 34), fill=(255, 255, 248, 255))
        if hit and letter == '右':
            d.ellipse((cx - 86, y - 39, cx + 86, y + 33), fill=(255, 244, 172, 235))
        text(d, (cx, y + 128), letter, 76, (255, 250, 228, 255), stroke=3)
    im.alpha_composite(o)


def feedback(im, kind):
    o = layer()
    d = ImageDraw.Draw(o)
    if kind == 'perfect':
        # Symmetrical centered fixed feedback bridge right above highway top (ZERO overlap with notes!)
        text(d, (515, 1360), 'Perfect!', 54, (255, 236, 152, 255), stroke=3)
        pill(d, (658, 1332, 836, 1388), (88, 52, 16, 220), rgba(GOLD), 2)
        text(d, (747, 1360), '6 連擊', 30, rgba(GOLD))
    elif kind == 'join':
        pill(d, (235, 1324, 971, 1398), (96, 52, 14, 235), rgba(GOLD), 3)
        text(d, (603, 1361), '甲龍加入樂團！＋鈴鼓聲部 ♪', 37, rgba(GOLD))
    im.alpha_composite(o)


def scene(joined, cue, hits, progress, notes, fb=None, hit=False, count=False):
    im = bg()
    scrim(im)
    band(im, joined, pop=(fb == 'join'), hero_happy=not count)
    highway(im, notes)
    drums(im, hit)
    # Render any note currently landing on the drumhead (t == 1) on top of the target ring
    if any(t == 1 for _, t in notes):
        o = layer()
        d = ImageDraw.Draw(o)
        for side, t in notes:
            if t == 1:
                note(d, 336 if side == 0 else 870, 2240, t, CY if side == 0 else OR)
        im.alpha_composite(o)
    hud(im, joined, cue, hits, progress)
    if fb:
        feedback(im, fb)
    if count:
        o = layer()
        d = ImageDraw.Draw(o)
        d.rounded_rectangle((335, 1555, 871, 1915), radius=64, fill=(14, 20, 38, 210), outline=(255, 224, 140, 150), width=3)
        text(d, (603, 1612), '準備好了嗎？', 44)
        text(d, (603, 1732), '3', 176, rgba(GOLD), stroke=4)
        for i in range(4):
            d.ellipse((508 + i * 54, 1808, 530 + i * 54, 1830), fill=rgba(GOLD, 255 if i == 2 else 85))
        text(d, (603, 1868), '換你打鼓！', 40)
        im.alpha_composite(o)
    return im.convert('RGB')


def finale():
    # Camera-zoomed & expanded starlit treehouse stage — ALL 5 dinosaurs stand ON the wooden concert stage!
    im = bg(scale=2.72, y=380)
    # Soft volumetric concert beams from top edge (Gaussian-blurred, ZERO sharp box top!)
    beams = layer()
    bd = ImageDraw.Draw(beams)
    for x in [210, 603, 996]:
        bd.polygon([(x - 65, 0), (x + 65, 0), (x + 280, 1920), (x - 280, 1920)], fill=(255, 218, 108, 42))
    im.alpha_composite(beams.filter(ImageFilter.GaussianBlur(30)))
    scrim(im, height=390, max_alpha=205)

    # All 5 REAL dinosaurs grounded right ON the zoomed wooden treehouse concert terrace (1:1 aspect ratio!)
    finale_specs = [
        (members[0], 256, 1345, 365),  # Pterodactyl upper-left on wooden stage
        (members[1], 952, 1380, 415),  # Brachiosaurus upper-right on wooden stage
        (members[2], 246, 1815, 405),  # Triceratops front-left on curved wooden deck
        (members[3], 956, 1815, 385),  # Ankylosaurus front-right on curved wooden deck
    ]
    for item, cx, fy, h in finale_specs:
        s = member_sprite(item, True)
        w, h = natural_dims(s, h)
        put(im, s, cx, fy, w, h, True)

    hero = old.composite_hero_dino(True)
    hw, hh = natural_dims(hero, 575)
    put(im, hero, 603, 1745, hw, hh, True)
    draw_wooden_mini_drums(im, 603, 1730, 575 / 390.0)

    # Warm glowing fireflies & floating musical notes rising around the concert stage
    o = layer()
    d = ImageDraw.Draw(o)
    random.seed(9)
    for k in range(72):
        x = random.randrange(40, 1166)
        y = random.randrange(410, 2260)
        c = rgba([GOLD, CY, OR, (215, 176, 255)][k % 4], 205)
        if k % 6 == 0:
            text(d, (x, y), '♪', random.randrange(30, 46), c, stroke=1)
        else:
            r = random.randrange(4, 9)
            d.ellipse((x - r, y - r, x + r, y + r), fill=c)

    text(d, (603, 218), '森林樂團全員大合奏 ♪', 62, rgba(GOLD), stroke=3)
    text(d, (603, 298), '最後一拍完成 · 樂團尾奏中', 33, (255, 250, 236, 240), stroke=2)
    pill(d, (492, 2385, 714, 2450), (14, 20, 35, 175), (255, 244, 210, 130), 2)
    text(d, (603, 2418), '點擊跳過', 32)
    im.alpha_composite(o)
    return im.convert('RGB')


def result():
    im = bg(2.28, 250).filter(ImageFilter.GaussianBlur(14))
    im.alpha_composite(Image.new('RGBA', (W, H), (8, 12, 30, 135)))

    # Real 5-dinosaur concert troupe banner (clean silhouettes, zero awkward tambourine/ukulele collision)
    troupe = [
        (members[0], 195, 835, 275),   # Pterodactyl
        (members[1], 1018, 825, 280),  # Brachiosaurus shifted slightly right/up for clean ukulele clearance
        (members[2], 305, 1025, 295),  # Triceratops
        (members[3], 885, 1025, 285),  # Ankylosaurus
    ]
    for item, cx, fy, h in troupe:
        s = member_sprite(item, True)
        w, h = natural_dims(s, h)
        put(im, s, cx, fy, w, h, True)
    hero = old.composite_hero_dino(True)
    hw, hh = natural_dims(hero, 420)
    put(im, hero, 603, 1015, hw, hh, True)
    draw_wooden_mini_drums(im, 603, 1004, 1.0)

    # Golden arc + glowing victory stars (center star larger & slightly raised!)
    gl = layer()
    gd = ImageDraw.Draw(gl)
    for sx, sy, sr in [(450, 1148, 62), (603, 1122, 80), (756, 1148, 62)]:
        gd.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(255, 212, 86, 95))
    im.alpha_composite(gl.filter(ImageFilter.GaussianBlur(22)))

    o = layer()
    d = ImageDraw.Draw(o)
    d.arc((96, 895, 1110, 1095), 0, 180, fill=rgba(GOLD, 185), width=5)
    text(d, (450, 1148), '★', 112, rgba(GOLD), stroke=3)
    text(d, (603, 1122), '★', 138, (255, 232, 126, 255), stroke=3)
    text(d, (756, 1148), '★', 112, rgba(GOLD), stroke=3)
    text(d, (603, 1280), '森林音樂會演出成功！', 64, stroke=3)

    # Sleek translucent twilight stats card
    d.rounded_rectangle((125, 1368, 1081, 1902), radius=54, fill=(14, 21, 42, 212), outline=(255, 225, 151, 140), width=3)
    pill(d, (402, 1404, 804, 1474), (112, 70, 18, 225), rgba(GOLD), 2)
    text(d, (603, 1439), '森林樂團 4/4', 40, rgba(GOLD))
    text(d, (345, 1554), '命中 30 / 32', 44)
    text(d, (855, 1554), '精準 26', 44)
    text(d, (603, 1630), '60 BPM', 34, (224, 232, 245, 220), bold=False)

    # 4 joined band member badges aligned cleanly along a shared baseline (1:1 aspect ratio!)
    badge_h = 136
    for item, cx in zip(members, [335, 513, 691, 869]):
        s = member_sprite(item, True)
        w, h = natural_dims(s, badge_h)
        o.alpha_composite(s.resize((w, h), Image.Resampling.LANCZOS), (cx - w // 2, 1842 - h))

    # Child-friendly tactile primary & secondary CTAs inside bottom safe area
    pill(d, (125, 1962, 1081, 2106), (222, 174, 62, 255), (255, 236, 168, 255), 4)
    text(d, (603, 2034), '下一場音樂會', 58, (26, 44, 34, 255))
    pill(d, (125, 2150, 1081, 2294), (24, 46, 66, 225), (144, 224, 214, 220), 4)
    text(d, (603, 2222), '再演奏一次', 54)
    text(d, (603, 2420), '返回選關', 36, (228, 234, 244, 225), bold=False)
    im.alpha_composite(o)
    return im.convert('RGB')


def save(im, name):
    for root in (A, D):
        im.save(root / name, 'PNG', optimize=True)
    print('SAVED', name, im.size)


def gallery(images, labels, title, subtitle=None, width=470):
    pad = 30
    head = 165 if subtitle else 125
    h = round(width * H / W)
    out = Image.new('RGB', (pad + len(images) * (width + pad), head + h + pad), (14, 18, 30))
    d = ImageDraw.Draw(out)
    text(d, (out.width // 2, 38), title, 34, rgba(GOLD))
    if subtitle:
        text(d, (out.width // 2, 84), subtitle, 27, (238, 242, 250, 240), bold=False)
    for i, (im, label) in enumerate(zip(images, labels)):
        x = pad + i * (width + pad)
        text(d, (x + width // 2, head - 26), label, 26)
        out.paste(im.resize((width, h), Image.Resampling.LANCZOS), (x, head))
    return out


def main():
    check_bounds()
    controlled = scene(set(), '再跟上 5 拍 · 邀三角龍', '命中 1/32', 0.24, [(1, t) for t in [0.17, 0.39, 0.62, 0.84, 1]])
    master = scene({0, 1}, '再跟上 2 拍 · 邀甲龍', '命中 18/32', 0.56, [(0, 0.22), (1, 0.48), (0, 0.74)], 'perfect', True)
    st1 = scene(set(), '先聽示範，準備跟打', '命中 0/32', 0.04, [(1, 0.14)], count=True)
    st3 = scene({0, 1, 2}, '再跟上 4 拍 · 邀長頸龍', '命中 24/32', 0.75, [(0, 0.25), (1, 0.54), (0, 0.80)], 'join')
    st4 = finale()
    st5 = result()

    files = [
        ('drum05c2_bplus_controlled_same_state.png', controlled),
        ('drum05c2_bplus_master.png', master),
        ('drum05c3_stage1_opening_countin.png', st1),
        ('drum05c3_stage2_playing.png', master),
        ('drum05c3_stage3_member_join.png', st3),
        ('drum05c3_stage4_encore_climax.png', st4),
        ('drum05c3_stage5_result.png', st5),
    ]
    for name, im in files:
        save(im, name)

    compare = gallery(
        [Image.open(A / 'drum04l_playing_build24.png').convert('RGB'), controlled],
        ['現況：Build 24', '新設計：B+（星光樹屋＋木質鼓面）'],
        'BeatLab DRUM-05C2 · B+ 同狀態控制對照',
        '控制變因：森林樂團 0/4 · 命中 1/32 · 60 BPM · 相同右軌 5 顆音符排列',
        650
    )
    save(compare, 'drum05c2_controlled_vs_build24.png')

    overview = gallery(
        [st1, master, st3, st4, st5],
        ['1. 開場與倒數', '2. 正式演奏', '3. 夥伴加入瞬間', '4. 全員合奏高潮', '5. 結算與重玩'],
        'BeatLab DRUM-05C3 · B+ 五階段完整遊戲流程（真實恐龍素材）'
    )
    save(overview, 'drum05c3_five_stages_overview.png')

    for root in (A, D):
        for name, _ in files + [('drum05c2_controlled_vs_build24.png', None), ('drum05c3_five_stages_overview.png', None)]:
            assert (root / name).stat().st_size > 0
    print('VERIFIED: all nine 1:1-ratio polished PNGs exist and are non-empty in both directories')


if __name__ == '__main__':
    main()
