#!/usr/bin/env python3
"""Reproducible generator for DRUM-05D BeatLab B+ Starlit Treehouse stage, foliage, and sculpted wooden drum assets."""

import hashlib
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO = Path(__file__).resolve().parents[2]
RAW_BG = REPO / "art-source/DRUM-05D/raw/starlit_treehouse_bg_raw.jpg"
OUT_ART = REPO / "art-source/DRUM-05D/exported"
ASSETS = REPO / "BeatLab/Resources/Assets.xcassets"

CY = (44, 214, 226)
OR = (255, 134, 64)
GOLD = (255, 224, 136)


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
                pass
    return ImageFont.load_default()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    h.update(path.read_bytes())
    return h.hexdigest()


def write_imageset(name: str, img: Image.Image) -> dict:
    OUT_ART.mkdir(parents=True, exist_ok=True)
    export_png = OUT_ART / f"{name}.png"
    img.save(export_png, "PNG", optimize=True)

    imageset = ASSETS / f"{name}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    asset_png = imageset / f"{name}.png"
    img.save(asset_png, "PNG", optimize=True)

    contents = {
        "images": [
            {"filename": f"{name}.png", "idiom": "universal", "scale": "3x"}
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (imageset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    return {
        "name": name,
        "size": list(img.size),
        "asset_path": str(asset_png.relative_to(REPO)),
        "export_path": str(export_png.relative_to(REPO)),
        "sha256": sha256_file(asset_png),
    }


def make_treehouse_bg() -> Image.Image:
    """Cropped & scaled B+ Starlit Treehouse Festival portrait background (1206x2622 @3x)."""
    W, H = 1206, 2622
    im = Image.open(RAW_BG).convert("RGB")
    scale = 2.28
    y0 = 340
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.Resampling.LANCZOS)
    x0 = (im.width - W) // 2
    crop_h = min(H, im.height - y0)
    crop = im.crop((x0, y0, x0 + W, y0 + crop_h)).convert("RGBA")

    if crop_h < H:
        base = Image.new("RGBA", (W, H), (10, 22, 32, 255))
        strip = crop.crop((0, max(0, crop_h - 40), W, crop_h)).resize((1, 1), Image.Resampling.BILINEAR).getpixel((0, 0))
        bd = ImageDraw.Draw(base)
        for yy in range(max(0, crop_h - 140), H):
            t = max(0.0, min(1.0, (yy - (crop_h - 140)) / max(1, H - (crop_h - 140))))
            r = int(strip[0] * (1 - t) + 9 * t)
            g = int(strip[1] * (1 - t) + 21 * t)
            b = int(strip[2] * (1 - t) + 32 * t)
            bd.line((0, yy, W, yy), fill=(r, g, b, 255))
        fade = 160
        alpha = Image.new("L", (W, crop_h), 255)
        ad = ImageDraw.Draw(alpha)
        for dy in range(fade):
            yy = crop_h - fade + dy
            if yy >= 0:
                ad.line((0, yy, W, yy), fill=int(255 * (1.0 - dy / fade) ** 1.2))
        crop.putalpha(alpha)
        base.alpha_composite(crop, (0, 0))
        out = base
    else:
        out = crop

    # Subtle twilight vignette at very top so floating HUD text has high contrast everywhere
    scrim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scrim)
    for y in range(360):
        a = round(165 * (1.0 - y / 360.0) ** 1.2)
        sd.line((0, y, W, y), fill=(8, 12, 28, a))
    out.alpha_composite(scrim)
    return out.convert("RGB")


def make_foliage_cluster(side: str) -> Image.Image:
    """Organic storybook twilight fern & glowing mushroom bush cluster for peeking unjoined band friends."""
    W, H = 380, 360
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def draw_pointed_leaf(cx, cy, length, width, angle_deg, base_rgb, tip_rgb):
        leaf = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ld = ImageDraw.Draw(leaf)
        pts = []
        steps = 24
        for i in range(steps + 1):
            t = i / steps
            x = -length * 0.45 + length * t
            y = -math.sin(t * math.pi) ** 0.85 * (width * 0.52)
            pts.append((cx + x, cy + y))
        for i in range(steps, -1, -1):
            t = i / steps
            x = -length * 0.45 + length * t
            y = math.sin(t * math.pi) ** 0.85 * (width * 0.52)
            pts.append((cx + x, cy + y))
        ld.polygon(pts, fill=(*base_rgb, 242), outline=(14, 34, 42, 210))
        # Inner lighter upper half-blade for painted storybook depth
        inner = []
        for i in range(steps + 1):
            t = i / steps
            x = -length * 0.36 + length * 0.84 * t
            y = -math.sin(t * math.pi) ** 0.9 * (width * 0.36)
            inner.append((cx + x, cy + y))
        for i in range(steps, -1, -1):
            t = i / steps
            x = -length * 0.36 + length * 0.84 * t
            y = -math.sin(t * math.pi) ** 0.9 * (width * 0.04)
            inner.append((cx + x, cy + y))
        ld.polygon(inner, fill=(*tip_rgb, 115))
        ld.line((cx - length * 0.38, cy, cx + length * 0.40, cy), fill=(*tip_rgb, 145), width=3)
        leaf = leaf.rotate(angle_deg, resample=Image.Resampling.BICUBIC, center=(cx, cy))
        img.alpha_composite(leaf)

    # Lush overlapping storybook fronds radiating naturally from bottom-left stage edge
    fronds = [
        (78, 280, 210, 108, -8, (14, 42, 48), (52, 134, 128)),
        (145, 305, 225, 96, 6, (12, 38, 46), (44, 118, 116)),
        (68, 212, 195, 96, -30, (18, 54, 58), (74, 168, 158)),
        (128, 245, 190, 88, -14, (22, 66, 66), (86, 188, 174)),
        (52, 142, 165, 82, -52, (20, 60, 64), (96, 206, 198)),
        (188, 295, 175, 76, 16, (18, 52, 56), (72, 166, 154)),
        (95, 176, 155, 74, -22, (26, 76, 74), (108, 216, 204)),
    ]
    for f in fronds:
        draw_pointed_leaf(*f)

    # Soft bioluminescent teal glow + storybook mushroom & firefly motes
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((150, 222, 245, 302), fill=(72, 228, 220, 90))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(18)))

    m = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(m)
    md.rounded_rectangle((188, 260, 208, 314), radius=8, fill=(214, 236, 228, 240), outline=(22, 40, 48, 200), width=3)
    md.pieslice((160, 230, 236, 296), start=180, end=360, fill=(78, 218, 214, 245), outline=(22, 40, 48, 200), width=4)
    for sx, sy, sr in [(182, 249, 6), (206, 244, 8), (218, 258, 5)]:
        md.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(224, 255, 250, 235))
    for fx, fy, fr in [(92, 134, 6), (160, 176, 5), (242, 208, 4), (74, 228, 5)]:
        md.ellipse((fx - fr, fy - fr, fx + fr, fy + fr), fill=(255, 232, 146, 235))
    img.alpha_composite(m)

    if side == "right":
        img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return img


def make_drum_shell(col: tuple, label_text: str) -> Image.Image:
    """Direction A sculpted cylindrical wooden-stave drum barrel shell (440x280 @3x), cleanly masked."""
    W, H = 440, 280
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cx = W // 2
    x0, x1 = cx - 186, cx + 186
    y_top, y_bot = 36, 244
    outline = (58, 36, 24, 245)  # Warm deep umber outline matching storybook wood!

    # Grounding shadow under shell
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((x0 - 16, y_bot - 48, x1 + 16, y_bot + 26), fill=(6, 10, 18, 170))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))

    # Masked cylindrical wooden stave barrel (zero corner overhang!)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle((x0, y_top, x1, y_bot), radius=58, fill=255)
    barrel = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(barrel)
    for x in range(x0, x1 + 1):
        u = (x - cx) / 186.0
        shade = max(0.58, 1.08 - 0.44 * (u * u))
        sc = (min(255, int(col[0] * shade)), min(255, int(col[1] * shade)), min(255, int(col[2] * shade)), 255)
        bd.line((x, y_top, x, y_bot), fill=sc)
    # Subtle stave plank seam lines
    for dx in (-150, -96, -32, 32, 96, 150):
        bd.line((cx + dx, y_top, cx + dx, y_bot), fill=(42, 28, 22, 55), width=2)
    # Brass stave straps & rivets
    for dx in (-125, -65, 65, 125):
        bd.line((cx + dx, y_top + 28, cx + dx, y_bot - 22), fill=(224, 178, 104, 245), width=7)
        for yy in (y_top + 46, y_bot - 36):
            bd.ellipse((cx + dx - 6, yy - 6, cx + dx + 6, yy + 6), fill=(255, 236, 168, 255), outline=outline, width=2)
    barrel.putalpha(mask)
    img.alpha_composite(barrel)

    o = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    d.rounded_rectangle((x0, y_top, x1, y_bot), radius=58, outline=outline, width=6)
    d.text(
        (cx, y_top + 138),
        label_text,
        font=load_font(78, bold=True),
        fill=(255, 250, 228, 255),
        anchor="mm",
        stroke_width=3,
        stroke_fill=(44, 28, 20, 225),
    )
    img.alpha_composite(o)
    return img


def make_drum_head(col: tuple) -> Image.Image:
    """Direction A thick carved-wood rim + warm parchment leather drumhead + integrated color target ring (440x240 @3x)."""
    W, H = 440, 240
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = W // 2, H // 2
    x0, x1 = cx - 190, cx + 190
    outline = (58, 36, 24, 245)  # Warm dark wood umber instead of harsh black

    # Thick carved wood outer rim with warm bevel
    d.ellipse((x0, cy - 101, x1, cy + 101), fill=(138, 82, 42, 255), outline=outline, width=6)
    d.ellipse((x0 + 13, cy - 90, x1 - 13, cy + 84), fill=(196, 134, 78, 255), outline=(238, 186, 118, 255), width=4)
    # Warm cream leather drumhead + subtle sunlit upper sheen BEFORE target ring
    d.ellipse((x0 + 28, cy - 78, x1 - 28, cy + 70), fill=(254, 244, 212, 255), outline=(92, 58, 34, 245), width=4)
    d.ellipse((cx - 104, cy - 66, cx + 54, cy - 20), fill=(255, 252, 236, 255))
    # Crisp integrated lane-color hit target ring on top
    d.ellipse((cx - 114, cy - 56, cx + 114, cy + 48), outline=(*col, 255), width=11)
    d.ellipse((cx - 108, cy - 52, cx + 108, cy + 44), outline=(255, 255, 244, 235), width=3)
    return img


def make_mini_drum(col: tuple) -> Image.Image:
    """Matching miniature wooden-rimmed stage drum for Hero Dinosaur's front kit (220x170 @3x)."""
    W, H = 220, 170
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2
    dw, dh = 148, 92
    y_base = 142
    dark = tuple(max(0, int(c * 0.68)) for c in col)
    outline = (28, 20, 18, 245)

    d.ellipse((cx - dw // 2 - 10, y_base - 12, cx + dw // 2 + 10, y_base + 22), fill=(10, 12, 20, 115))
    d.rounded_rectangle((cx - dw // 2, y_base - dh, cx + dw // 2, y_base + 6), radius=22, fill=(*col, 255), outline=outline, width=6)
    d.rectangle((cx - dw // 2 + 6, y_base - dh + 18, cx - dw // 2 + 30, y_base - 4), fill=(*dark, 255))
    d.rectangle((cx + dw // 2 - 30, y_base - dh + 18, cx + dw // 2 - 6, y_base - 4), fill=(*dark, 255))
    d.rounded_rectangle((cx - dw // 2, y_base - dh, cx + dw // 2, y_base + 6), radius=22, outline=outline, width=6)
    for sx in (-36, 36):
        d.line((cx + sx, y_base - dh + 20, cx + sx, y_base - 6), fill=(224, 182, 108, 225), width=5)
    d.ellipse((cx - dw // 2 - 8, y_base - dh - 26, cx + dw // 2 + 8, y_base - dh + 28), fill=(142, 86, 44, 255), outline=outline, width=6)
    d.ellipse((cx - dw // 2 + 8, y_base - dh - 16, cx + dw // 2 - 8, y_base - dh + 18), fill=(254, 245, 218, 255), outline=(196, 134, 78, 255), width=4)
    d.ellipse((cx - dw // 2 + 26, y_base - dh - 6, cx + dw // 2 - 26, y_base - dh + 10), outline=(*col, 165), width=3)
    return img


def main():
    assert RAW_BG.exists(), f"Missing raw background: {RAW_BG}"
    entries = [
        write_imageset("DrummerStageTreehouseBg", make_treehouse_bg()),
        write_imageset("DrummerStageFoliageLeft", make_foliage_cluster("left")),
        write_imageset("DrummerStageFoliageRight", make_foliage_cluster("right")),
        write_imageset("DrummerDrumShellLeft", make_drum_shell(CY, "左")),
        write_imageset("DrummerDrumShellRight", make_drum_shell(OR, "右")),
        write_imageset("DrummerDrumHeadLeft", make_drum_head(CY)),
        write_imageset("DrummerDrumHeadRight", make_drum_head(OR)),
        write_imageset("DrummerMiniDrumLeft", make_mini_drum(CY)),
        write_imageset("DrummerMiniDrumRight", make_mini_drum(OR)),
    ]
    manifest = {
        "slice": "DRUM-05D",
        "generator": "art-source/DRUM-05D/generate_bplus_assets.py",
        "raw_background": {
            "path": str(RAW_BG.relative_to(REPO)),
            "sha256": sha256_file(RAW_BG),
            "source_note": "Generated via built-in Antigravity image-generator (zero paid API); commercial App Store licensing verification remains tracked as open item.",
        },
        "assets": entries,
    }
    manifest_path = REPO / "art-source/DRUM-05D/manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"DRUM-05D exported {len(entries)} @3x imagesets into Assets.xcassets and wrote {manifest_path}")
    for e in entries:
        print(f"  - {e['name']}: {e['size'][0]}x{e['size'][1]} sha256={e['sha256'][:12]}")


if __name__ == "__main__":
    main()
