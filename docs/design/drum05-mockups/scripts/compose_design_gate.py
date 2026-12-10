import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

REPO = Path("/Volumes/Mac mini Archive/source_code/BeatLab")
ART = Path("/Users/macminim4/.gemini/antigravity/brain/3fccce48-d260-40e5-8b7d-7eee01c1f1a3")
OUT_DOCS = REPO / "docs/design/drum05-mockups"
OUT_DOCS.mkdir(parents=True, exist_ok=True)

W, H = 1206, 2622  # Exact iPhone 17 @3x portrait resolution matching Build 24


def load_font(size: int, bold: bool = True):
    candidates = [
        ("/System/Library/Fonts/PingFang.ttc", 2 if bold else 0),
        ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
        ("/System/Library/Fonts/Hiragino Sans GB.ttc", 2 if bold else 0),
    ]
    for path, idx in candidates:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                try:
                    return ImageFont.truetype(path, size=size)
                except Exception:
                    pass
    return ImageFont.load_default()


def fit_cover(im: Image.Image, tw: int, th: int) -> Image.Image:
    sw, sh = im.size
    scale = max(tw / sw, th / sh)
    nw, nh = int(round(sw * scale)), int(round(sh * scale))
    resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
    x0 = (nw - tw) // 2
    y0 = (nh - th) // 2
    return resized.crop((x0, y0, x0 + tw, y0 + th)).convert("RGBA")


def composite_hero_dino(happy: bool = True) -> Image.Image:
    base = REPO / "art-source/DRUM-03"
    body = Image.open(base / "DrumDinoBody.png").convert("RGBA")
    head = Image.open(base / ("DrumDinoHeadHappy.png" if happy else "DrumDinoHead.png")).convert("RGBA")
    arm_l = Image.open(base / "DrumDinoArmLeft.png").convert("RGBA")
    arm_r = Image.open(base / "DrumDinoArmRight.png").convert("RGBA")
    canvas = Image.new("RGBA", body.size, (0, 0, 0, 0))
    for part in (body, head, arm_l, arm_r):
        canvas = Image.alpha_composite(canvas, part)
    bbox = canvas.getbbox()
    return canvas.crop(bbox) if bbox else canvas


def composite_band_member(folder: str, prefix: str, joined: bool, tint_rgb, shadow_strength: float = 0.55) -> Image.Image:
    base_dir = REPO / "art-source/DRUM-04I" / folder
    body = Image.open(base_dir / f"{prefix}{'Happy' if joined else 'Base'}.png").convert("RGBA")
    inst = Image.open(base_dir / f"{prefix}Instrument.png").convert("RGBA")
    canvas = Image.alpha_composite(body, inst)
    bbox = canvas.getbbox()
    if bbox:
        canvas = canvas.crop(bbox)
    if not joined:
        # Natural unlit twilight/ambient dimming — NO floating circular badges!
        r, g, b, a = canvas.split()
        rgb = Image.merge("RGB", (r, g, b))
        rgb = ImageEnhance.Color(rgb).enhance(0.45)
        rgb = ImageEnhance.Brightness(rgb).enhance(0.62)
        tint_layer = Image.new("RGB", rgb.size, tint_rgb)
        rgb = Image.blend(rgb, tint_layer, shadow_strength * 0.45)
        a = a.point(lambda p: int(p * 0.86))
        canvas = Image.merge("RGBA", (*rgb.split(), a))
    else:
        # Subtle warm stage light harmony
        r, g, b, a = canvas.split()
        rgb = Image.merge("RGB", (r, g, b))
        warm = Image.new("RGB", rgb.size, tint_rgb)
        rgb = Image.blend(rgb, warm, 0.08)
        canvas = Image.merge("RGBA", (*rgb.split(), a))
    return canvas


def place_dino_with_shadow(canvas: Image.Image, dino: Image.Image, cx: int, foot_y: int, target_h: int, shadow_alpha: int = 125, warm_rim_rgb=None):
    scale = target_h / dino.height
    nw, nh = int(round(dino.width * scale)), int(round(dino.height * scale))
    spr = dino.resize((nw, nh), Image.Resampling.LANCZOS)

    # Grounded soft elliptical contact shadow right on wooden stage floor
    sh_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh_layer)
    sw = int(nw * 0.72)
    sh = max(18, int(nh * 0.14))
    sd.ellipse([cx - sw // 2, foot_y - sh // 2, cx + sw // 2, foot_y + sh // 2], fill=(12, 10, 22, shadow_alpha))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(radius=14))
    canvas.alpha_composite(sh_layer)

    # Optional subtle ambient floor bounce glow under joined dinosaur
    if warm_rim_rgb is not None:
        glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gw = int(nw * 0.88)
        gh = max(24, int(nh * 0.18))
        gd.ellipse([cx - gw // 2, foot_y - gh // 2, cx + gw // 2, foot_y + gh // 2], fill=(*warm_rim_rgb, 65))
        glow = glow.filter(ImageFilter.GaussianBlur(radius=22))
        canvas.alpha_composite(glow)

    x0 = cx - nw // 2
    y0 = foot_y - nh + int(nh * 0.06)
    canvas.alpha_composite(spr, (x0, y0))


def draw_mini_front_drums(canvas: Image.Image, cx: int, y_base: int, scale_f: float, left_col, right_col):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for side, col in [(-1, left_col), (1, right_col)]:
        dx = cx + int(side * 125 * scale_f)
        dw = int(112 * scale_f)
        dh = int(74 * scale_f)
        # shadow
        d.ellipse([dx - dw // 2 - 6, y_base - 8, dx + dw // 2 + 6, y_base + 22], fill=(10, 12, 20, 110))
        # shell
        d.rounded_rectangle([dx - dw // 2, y_base - dh, dx + dw // 2, y_base + 6], radius=18, fill=col, outline=(28, 22, 20, 220), width=4)
        # wood/rim highlight
        d.ellipse([dx - dw // 2 - 4, y_base - dh - 18, dx + dw // 2 + 4, y_base - dh + 22], fill=(252, 244, 222, 255), outline=col, width=7)
        d.ellipse([dx - dw // 2 + 12, y_base - dh - 8, dx + dw // 2 - 12, y_base - dh + 12], outline=(*col[:3], 110), width=3)
    canvas.alpha_composite(layer)


def draw_perspective_highway(canvas: Image.Image, style: str, stage_edge_y: int, drum_y: int, left_col, right_col):
    """Scenic perspective rhythm highway — ZERO boxy engineering rectangles!"""
    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)

    top_l, top_r = int(W * 0.28), int(W * 0.72)
    bot_l, bot_r = int(W * 0.07), int(W * 0.93)
    mid_top, mid_bot = W // 2, W // 2

    if style == "A":
        # Warm glowing wooden boardwalk + soft firefly rails
        deck_col = (24, 34, 34, 155)
        edge_col = (255, 212, 118, 175)
        divider_col = (255, 224, 150, 95)
    elif style == "B":
        # Luminous concert catwalk runway with glowing neon teal/gold edge beams
        deck_col = (14, 24, 46, 175)
        edge_col = (105, 242, 248, 205)
        divider_col = (255, 216, 108, 120)
    else:
        # Direction C: Warm shaded storybook meadow path framed by timber rails
        deck_col = (28, 56, 44, 150)
        edge_col = (255, 234, 165, 195)
        divider_col = (255, 245, 205, 115)

    # Main perspective runway trapezoid
    poly = [(top_l, stage_edge_y), (top_r, stage_edge_y), (bot_r, drum_y + 40), (bot_l, drum_y + 40)]
    d.polygon(poly, fill=deck_col)

    # Subtle colored tint wash on left & right lanes
    left_poly = [(top_l, stage_edge_y), (mid_top, stage_edge_y), (mid_bot, drum_y + 40), (bot_l, drum_y + 40)]
    right_poly = [(mid_top, stage_edge_y), (top_r, stage_edge_y), (bot_r, drum_y + 40), (mid_bot, drum_y + 40)]
    d.polygon(left_poly, fill=(*left_col, 34))
    d.polygon(right_poly, fill=(*right_col, 34))

    # Perspective horizontal beat guide lines (depth-spaced!)
    for step in range(1, 6):
        t = (step / 6.0) ** 1.25
        y = int(stage_edge_y + (drum_y - stage_edge_y) * t)
        xl = int(top_l + (bot_l - top_l) * t)
        xr = int(top_r + (bot_r - top_r) * t)
        alpha = int(40 + 75 * t)
        d.line([(xl + 16, y), (xr - 16, y)], fill=(255, 248, 228, alpha), width=max(2, int(2 + 2 * t)))

    # Glowing outer perspective rails + soft center guide
    glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.line([(top_l, stage_edge_y), (bot_l, drum_y + 40)], fill=edge_col, width=10)
    gd.line([(top_r, stage_edge_y), (bot_r, drum_y + 40)], fill=edge_col, width=10)
    gd.line([(mid_top, stage_edge_y), (mid_bot, drum_y + 40)], fill=divider_col, width=4)
    glow = glow.filter(ImageFilter.GaussianBlur(radius=6))
    overlay.alpha_composite(glow)

    d.line([(top_l, stage_edge_y), (bot_l, drum_y + 40)], fill=edge_col, width=5)
    d.line([(top_r, stage_edge_y), (bot_r, drum_y + 40)], fill=edge_col, width=5)
    d.line([(mid_top, stage_edge_y), (mid_bot, drum_y + 40)], fill=divider_col, width=3)

    # Center-lane perspective tracks for left & right notes
    def lane_center_x(side: int, t: float) -> int:
        xl = top_l + (bot_l - top_l) * t
        xr = top_r + (bot_r - top_r) * t
        xm = W / 2.0
        return int((xl + xm) / 2.0 if side == 0 else (xm + xr) / 2.0)

    # Draw depth-scaled glowing 3D rhythm notes!
    notes = [
        (0, 0.22),
        (1, 0.46),
        (0, 0.72),
    ]
    for side, t in notes:
        nx = lane_center_x(side, t)
        ny = int(stage_edge_y + (drum_y - stage_edge_y) * (t ** 1.18))
        col = left_col if side == 0 else right_col
        rx = int(52 + 64 * t)
        ry = int(26 + 32 * t)
        # Soft outer glow
        ng = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ngd = ImageDraw.Draw(ng)
        ngd.ellipse([nx - rx - 14, ny - ry - 10, nx + rx + 14, ny + ry + 10], fill=(*col, 115))
        ng = ng.filter(ImageFilter.GaussianBlur(radius=12))
        overlay.alpha_composite(ng)
        # Dark storybook outline + bright rim + cream center
        d.ellipse([nx - rx - 5, ny - ry - 5, nx + rx + 5, ny + ry + 5], fill=(24, 18, 22, 235))
        d.ellipse([nx - rx, ny - ry, nx + rx, ny + ry], fill=(255, 255, 255, 255))
        d.ellipse([nx - rx + 8, ny - ry + 6, nx + rx - 8, ny + ry - 6], fill=col)
        d.ellipse([nx - int(rx * 0.56), ny - int(ry * 0.54), nx + int(rx * 0.56), ny + int(ry * 0.54)], fill=(255, 248, 228, 255))
        # Subtle specular shine
        d.ellipse([nx - int(rx * 0.36), ny - int(ry * 0.42), nx - int(rx * 0.02), ny - int(ry * 0.14)], fill=(255, 255, 255, 190))

    canvas.alpha_composite(overlay)
    return lane_center_x(0, 1.0), lane_center_x(1, 1.0)


def draw_sculptural_drums(canvas: Image.Image, lx: int, rx: int, drum_y: int, style: str, left_col, right_col):
    """Tactile, sculptural 3D children's drums with wooden staves, thick rims, and Perfect shockwave."""
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    font_lr = load_font(78, bold=True)

    # Golden Perfect shockwave on the right drum (hitting note at t=0.91!)
    wave = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    wd = ImageDraw.Draw(wave)
    wd.ellipse([rx - 220, drum_y - 115, rx + 220, drum_y + 115], outline=(255, 218, 92, 220), width=14)
    wd.ellipse([rx - 255, drum_y - 135, rx + 255, drum_y + 135], outline=(255, 226, 130, 110), width=6)
    wave = wave.filter(ImageFilter.GaussianBlur(radius=6))
    canvas.alpha_composite(wave)

    for idx, (cx, col, label_txt) in enumerate([(lx, left_col, "左"), (rx, right_col, "右")]):
        dw = 350
        dh = 210
        head_ry = 94

        # Deep grounding drop shadow under drum
        sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.ellipse([cx - dw // 2 - 22, drum_y + dh - 58, cx + dw // 2 + 22, drum_y + dh + 42], fill=(8, 10, 16, 185))
        sh = sh.filter(ImageFilter.GaussianBlur(radius=18))
        canvas.alpha_composite(sh)

        # Sculptural drum shell body (rounded wooden/painted barrel with depth shading)
        dark_col = tuple(max(0, int(c * 0.62)) for c in col)
        mid_col = tuple(max(0, int(c * 0.85)) for c in col)
        light_col = tuple(min(255, int(c * 1.15)) for c in col)
        outline_col = (34, 24, 22, 245)

        # Lower rim curve
        d.ellipse([cx - dw // 2, drum_y + dh - 92, cx + dw // 2, drum_y + dh + 18], fill=dark_col, outline=outline_col, width=7)
        d.rectangle([cx - dw // 2, drum_y, cx + dw // 2, drum_y + dh - 36], fill=col)
        # Left/right cylindrical shading bands
        d.rectangle([cx - dw // 2, drum_y, cx - dw // 2 + 54, drum_y + dh - 36], fill=dark_col)
        d.rectangle([cx + dw // 2 - 54, drum_y, cx + dw // 2, drum_y + dh - 36], fill=dark_col)
        d.rectangle([cx - dw // 2 + 54, drum_y, cx - dw // 2 + 104, drum_y + dh - 36], fill=mid_col)
        d.rectangle([cx - 46, drum_y, cx + 46, drum_y + dh - 36], fill=light_col)
        # Outer side outlines
        d.line([(cx - dw // 2, drum_y), (cx - dw // 2, drum_y + dh - 36)], fill=outline_col, width=7)
        d.line([(cx + dw // 2, drum_y), (cx + dw // 2, drum_y + dh - 36)], fill=outline_col, width=7)

        # Wooden / golden decorative rivets & vertical stave straps
        strap_col = (244, 212, 138, 225) if style != "B" else (255, 240, 180, 235)
        for sx in (-125, -45, 45, 125):
            d.line([(cx + sx, drum_y + 38), (cx + sx, drum_y + dh - 18)], fill=strap_col, width=6)
            d.ellipse([cx + sx - 9, drum_y + 54, cx + sx + 9, drum_y + 72], fill=(255, 236, 170, 255), outline=outline_col, width=3)

        # Thick sculpted wooden / painted top rim
        rim_col = (146, 92, 48, 255) if style == "A" else col
        d.ellipse([cx - dw // 2 - 14, drum_y - head_ry - 10, cx + dw // 2 + 14, drum_y + head_ry + 18], fill=rim_col, outline=outline_col, width=7)
        # Cream leather drumhead with warm tension gradient rings
        d.ellipse([cx - dw // 2 + 8, drum_y - head_ry + 6, cx + dw // 2 - 8, drum_y + head_ry - 4], fill=(252, 243, 220, 255), outline=(222, 198, 160, 255), width=6)
        d.ellipse([cx - dw // 2 + 42, drum_y - head_ry + 24, cx + dw // 2 - 42, drum_y + head_ry - 22], outline=(*col, 130), width=4)
        # Glossy top highlight arc (opaque sunlit cream so RGBA Draw doesn't punch a translucent hole!)
        d.ellipse([cx - 95, drum_y - head_ry + 18, cx + 45, drum_y - 14], fill=(255, 252, 242, 255))

        # Style B adds cute subtle festival eyes on drum shell (Taiko / DrumDrum charm!)
        if style == "B":
            eye_y = drum_y + 114
            for ex in (-44, 44):
                d.ellipse([cx + ex - 10, eye_y - 12, cx + ex + 10, eye_y + 12], fill=(34, 24, 22, 240))
                d.ellipse([cx + ex - 4, eye_y - 8, cx + ex + 2, eye_y - 2], fill=(255, 255, 255, 255))
            d.arc([cx - 22, eye_y + 6, cx + 22, eye_y + 34], start=15, end=165, fill=(34, 24, 22, 240), width=5)
        else:
            # Crisp hand label on drum body
            tb = d.textbbox((0, 0), label_txt, font=font_lr)
            tw, th = tb[2] - tb[0], tb[3] - tb[1]
            ty = drum_y + 100
            d.text((cx - tw // 2 + 3, ty + 3), label_txt, font=font_lr, fill=(24, 18, 22, 190))
            d.text((cx - tw // 2, ty), label_txt, font=font_lr, fill=(255, 255, 255, 255))

        if style == "B":
            # Crisp smaller L/R badge on drumhead center
            f_sm = load_font(56, bold=True)
            tb = d.textbbox((0, 0), label_txt, font=f_sm)
            tw, th = tb[2] - tb[0], tb[3] - tb[1]
            d.text((cx - tw // 2, drum_y - th // 2 - 8), label_txt, font=f_sm, fill=(*dark_col, 235))

    canvas.alpha_composite(layer)


def draw_minimal_hud(canvas: Image.Image, style: str, joined_count: int, next_cue: str, hits_str: str, show_perfect: bool = True, combo_val: int = 6):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    # Top dark scrim only at very top for effortless HUD legibility without hard boxes
    scrim = Image.new("RGBA", (W, 380), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scrim)
    scrim_rgb = (12, 18, 24) if style != "C" else (22, 38, 28)
    max_a = 180 if style != "C" else 220
    for y in range(380):
        a = int(max_a * (1 - y / 380) ** 1.15)
        sd.line([(0, y), (W, y)], fill=(*scrim_rgb, a))
    canvas.alpha_composite(scrim, (0, 0))

    f_title = load_font(46, bold=True)
    f_goal = load_font(36, bold=True)
    f_cue = load_font(34, bold=True)
    f_meta = load_font(28, bold=False)

    # Top title + pause/close buttons
    y_top = 135
    d.text((48, y_top), "第 3 關 · 森林音樂會", font=f_title, fill=(255, 252, 244, 255))
    for bx, sym in [(W - 196, "||"), (W - 92, "×")]:
        d.ellipse([bx - 42, y_top - 10, bx + 42, y_top + 74], fill=(22, 26, 40, 185), outline=(255, 245, 215, 110), width=3)
        f_btn = load_font(38 if sym == "||" else 48, bold=True)
        tb = d.textbbox((0, 0), sym, font=f_btn)
        d.text((bx - (tb[2] - tb[0]) // 2, y_top + 32 - (tb[3] - tb[1]) // 2 - 4), sym, font=f_btn, fill=(255, 255, 255, 245))

    # Row 2: Single clean floating game goal pill ("森林樂團 2/4" + 4 gold dots + concise cue)
    y_goal = 228
    goal_txt = f"森林樂團 {joined_count}/4"
    d.rounded_rectangle([46, y_goal, 314, y_goal + 62], radius=31, fill=(255, 206, 78, 235))
    d.text((70, y_goal + 10), goal_txt, font=f_goal, fill=(38, 26, 12, 255))
    for i in range(4):
        px = 344 + i * 34
        py = y_goal + 31
        filled = i < joined_count
        d.ellipse([px - 11, py - 11, px + 11, py + 11],
                  fill=(255, 214, 92, 255) if filled else (255, 255, 255, 45),
                  outline=(255, 226, 130, 220), width=3)
    d.text((484, y_goal + 12), next_cue, font=f_cue, fill=(255, 252, 244, 245))

    # Slim song progress bar + low-weight metadata
    y_bar = 310
    d.text((48, y_bar - 6), hits_str, font=f_meta, fill=(230, 235, 242, 185))
    bar_x0, bar_x1 = 228, W - 210
    d.rounded_rectangle([bar_x0, y_bar + 8, bar_x1, y_bar + 20], radius=6, fill=(255, 255, 255, 55))
    d.rounded_rectangle([bar_x0, y_bar + 8, bar_x0 + int((bar_x1 - bar_x0) * 0.58), y_bar + 20], radius=6, fill=(255, 214, 92, 240))
    d.text((W - 186, y_bar - 6), "60 BPM", font=f_meta, fill=(230, 235, 242, 185))

    # Out-of-lane Perfect + Combo excitement floating cleanly in center channel!
    if show_perfect:
        f_perf = load_font(66, bold=True)
        ptxt = "Perfect!"
        tb = d.textbbox((0, 0), ptxt, font=f_perf)
        px = W // 2 - (tb[2] - tb[0]) // 2
        py = 1975
        d.text((px + 4, py + 5), ptxt, font=f_perf, fill=(24, 16, 12, 210))
        d.text((px, py), ptxt, font=f_perf, fill=(255, 222, 92, 255))

        f_combo = load_font(92, bold=True)
        f_ccap = load_font(34, bold=True)
        ctxt = f"{combo_val}"
        tb2 = d.textbbox((0, 0), ctxt, font=f_combo)
        cx = W // 2 - (tb2[2] - tb2[0]) // 2
        cy = 1545
        d.text((cx + 4, cy + 5), ctxt, font=f_combo, fill=(24, 16, 12, 195))
        d.text((cx, cy), ctxt, font=f_combo, fill=(255, 248, 220, 255))
        cap = "連擊"
        tb3 = d.textbbox((0, 0), cap, font=f_ccap)
        d.text((W // 2 - (tb3[2] - tb3[0]) // 2, cy + 104), cap, font=f_ccap, fill=(255, 224, 120, 235))

    canvas.alpha_composite(layer)


def build_mockup(style: str, bg_path: Path, out_name: str, joined_indices: set, next_cue: str, hits_str: str, encore: bool = False):
    bg = fit_cover(Image.open(bg_path), W, H)
    canvas = bg.copy()

    # Load REAL BeatLab transparent dinosaur PNG assets!
    hero = composite_hero_dino(happy=True)

    if style == "A":
        left_col, right_col = (48, 196, 204), (248, 134, 62)
        tint_unlit, tint_lit = (24, 46, 52), (255, 206, 120)
        stage_edge_y = 1365
        drum_y = 2285
        # Stand ALL 5 dinosaurs naturally on the curved wooden amphitheater deck!
        band_specs = [
            ("pterodactyl", "BandPterodactyl", 1, int(W * 0.27), 975, 265),
            ("brachiosaurus", "BandBrachiosaurus", 3, int(W * 0.74), 1015, 285),
            ("triceratops", "BandTriceratops", 0, int(W * 0.16), 1195, 290),
            ("ankylosaurus", "BandAnkylosaurus", 2, int(W * 0.84), 1195, 285),
        ]
        hero_pos = (W // 2, 1225, 390)
    elif style == "B":
        left_col, right_col = (54, 214, 226), (255, 124, 86)
        tint_unlit, tint_lit = (24, 34, 68), (150, 238, 255)
        stage_edge_y = 1395
        drum_y = 2285
        # Hero framed right inside the carved wooden treehouse arch, band on wooden terrace!
        band_specs = [
            ("pterodactyl", "BandPterodactyl", 1, int(W * 0.25), 1005, 265),
            ("brachiosaurus", "BandBrachiosaurus", 3, int(W * 0.75), 1025, 285),
            ("triceratops", "BandTriceratops", 0, int(W * 0.16), 1245, 295),
            ("ankylosaurus", "BandAnkylosaurus", 2, int(W * 0.84), 1245, 290),
        ]
        hero_pos = (W // 2, 1215, 385)
    else:
        # Direction C: Golden-Hour Sunlit Forest Carnival
        left_col, right_col = (34, 188, 198), (252, 122, 64)
        tint_unlit, tint_lit = (46, 68, 52), (255, 226, 150)
        stage_edge_y = 1410
        drum_y = 2285
        band_specs = [
            ("pterodactyl", "BandPterodactyl", 1, int(W * 0.27), 1040, 265),
            ("brachiosaurus", "BandBrachiosaurus", 3, int(W * 0.73), 1075, 285),
            ("triceratops", "BandTriceratops", 0, int(W * 0.16), 1265, 295),
            ("ankylosaurus", "BandAnkylosaurus", 2, int(W * 0.84), 1265, 290),
        ]
        hero_pos = (W // 2, 1280, 395)

    # Composite back-row then front-row band members with unified grounded shadows (ZERO circles!)
    for folder, prefix, idx, cx, fy, th in band_specs:
        is_j = idx in joined_indices
        spr = composite_band_member(folder, prefix, joined=is_j, tint_rgb=tint_lit if is_j else tint_unlit)
        place_dino_with_shadow(canvas, spr, cx, fy, th, shadow_alpha=135 if is_j else 90, warm_rim_rgb=tint_lit if is_j else None)

    # Hero drummer center + mini stage drums in front
    place_dino_with_shadow(canvas, hero, hero_pos[0], hero_pos[1], hero_pos[2], shadow_alpha=145, warm_rim_rgb=(255, 220, 120))
    draw_mini_front_drums(canvas, hero_pos[0], hero_pos[1] - 12, hero_pos[2] / 390.0, left_col, right_col)

    if not encore:
        lx, rx = draw_perspective_highway(canvas, style, stage_edge_y, drum_y, left_col, right_col)
        draw_sculptural_drums(canvas, lx, rx, drum_y, style, left_col, right_col)
        draw_minimal_hud(canvas, style, len(joined_indices), next_cue, hits_str, show_perfect=True, combo_val=6 if style != "C" else 8)
    else:
        # Pillar #5: 4/4 ENCORE CLIMAX — Empty rhythm highway fades out completely, full forest concert celebration!
        cel = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        cd = ImageDraw.Draw(cel)
        # Warm golden stage celebration sunbeams from top
        for sx in (int(W * 0.18), int(W * 0.50), int(W * 0.82)):
            beam = [(sx - 40, 0), (sx + 40, 0), (sx + 210, 1450), (sx - 210, 1450)]
            cd.polygon(beam, fill=(255, 224, 118, 38))
        # Colorful confetti & floating musical notes
        confetti_cols = [(255, 214, 76, 235), (62, 224, 228, 235), (255, 128, 86, 235), (188, 146, 255, 235), (130, 236, 140, 235)]
        f_note = load_font(62, bold=True)
        for i in range(42):
            cx = int((i * 173 + 95) % (W - 120) + 60)
            cy = int((i * 227 + 260) % 1650 + 260)
            col = confetti_cols[i % len(confetti_cols)]
            if i % 5 == 0:
                cd.text((cx, cy), "♪" if i % 2 == 0 else "♫", font=f_note, fill=col)
            else:
                cd.rounded_rectangle([cx, cy, cx + 22, cy + 12], radius=4, fill=col)
        cel = cel.filter(ImageFilter.GaussianBlur(radius=0.5))
        canvas.alpha_composite(cel)

        # Clean celebration banner in the open lower clearing where the highway faded away!
        ui = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ud = ImageDraw.Draw(ui)
        card_y = 1690
        ud.rounded_rectangle([96, card_y, W - 96, card_y + 420], radius=48, fill=(20, 26, 44, 215), outline=(255, 216, 102, 230), width=5)
        f_big = load_font(74, bold=True)
        f_sub = load_font(42, bold=True)
        t1 = "森林樂團全員大合奏！"
        tb1 = ud.textbbox((0, 0), t1, font=f_big)
        ud.text((W // 2 - (tb1[2] - tb1[0]) // 2, card_y + 72), t1, font=f_big, fill=(255, 222, 102, 255))
        t2 = "四位恐龍夥伴一起演奏尾奏中 ♪"
        tb2 = ud.textbbox((0, 0), t2, font=f_sub)
        ud.text((W // 2 - (tb2[2] - tb2[0]) // 2, card_y + 188), t2, font=f_sub, fill=(248, 245, 236, 240))
        # Subtle visual note wave dots
        for k in range(5):
            nx = W // 2 + (k - 2) * 86
            ny = card_y + 315 + int(math.sin(k * 1.1) * 14)
            ud.ellipse([nx - 18, ny - 18, nx + 18, ny + 18], fill=confetti_cols[k])
        canvas.alpha_composite(ui)
        draw_minimal_hud(canvas, style, 4, "全員大合奏中！", "命中 32/32", show_perfect=False)

    out_art = ART / out_name
    out_repo = OUT_DOCS / out_name
    canvas.convert("RGB").save(out_art, "PNG", optimize=True)
    canvas.convert("RGB").save(out_repo, "PNG", optimize=True)
    print(f"SAVED {out_art} ({canvas.size})")
    return canvas.convert("RGB")


def main():
    bg_a = ART / "beatlab_forest_concert_lantern_amphitheater_1796879307099.jpg"
    bg_b = ART / "beatlab_forest_concert_treehouse_bg_1796879347818.jpg"
    bg_c = ART / "beatlab_forest_concert_golden_hour_bg_final_1796879427141.jpg"

    img_a = build_mockup("A", bg_a, "drum05c_design_a_lantern_amphitheater.png", {0, 1}, "再跟上 2 拍 · 邀甲龍", "命中 18/32")
    img_b = build_mockup("B", bg_b, "drum05c_design_b_starlit_treehouse.png", {0, 1, 2}, "再跟上 2 拍 · 邀長頸龍", "命中 24/32")
    img_c = build_mockup("C", bg_c, "drum05c_design_c_golden_carnival.png", {0, 1}, "再跟上 3 拍 · 邀甲龍", "命中 17/32")
    img_encore = build_mockup("A", bg_a, "drum05c_encore_4of4_climax.png", {0, 1, 2, 3}, "全員大合奏中！", "命中 32/32", encore=True)

    # Create 4-column side-by-side comparison strip: Build 24 vs Design A vs Design B vs Design C!
    b24 = Image.open(ART / "drum04l_playing_build24.png").convert("RGB")
    col_w, col_h = 540, 1174
    pad = 36
    header_h = 110
    strip_w = pad + 4 * (col_w + pad)
    strip_h = header_h + col_h + pad
    strip = Image.new("RGB", (strip_w, strip_h), (18, 20, 30))
    sd = ImageDraw.Draw(strip)
    f_hdr = load_font(40, bold=True)
    items = [
        ("現況：Build 24", b24),
        ("方向 A：暖木營火森林劇場", img_a),
        ("方向 B：星光樹屋奇幻音樂節", img_b),
        ("方向 C：陽光林間派對大舞台", img_c),
    ]
    for i, (title, im) in enumerate(items):
        x = pad + i * (col_w + pad)
        thumb = im.resize((col_w, col_h), Image.Resampling.LANCZOS)
        strip.paste(thumb, (x, header_h))
        tb = sd.textbbox((0, 0), title, font=f_hdr)
        tx = x + (col_w - (tb[2] - tb[0])) // 2
        sd.text((tx, 36), title, font=f_hdr, fill=(255, 224, 112) if i > 0 else (195, 200, 215))

    strip.save(ART / "drum05c_side_by_side_comparison.png", "PNG", optimize=True)
    strip.save(OUT_DOCS / "drum05c_side_by_side_comparison.png", "PNG", optimize=True)
    print("SAVED comparison strip!")


if __name__ == "__main__":
    main()
