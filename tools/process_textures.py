#!/usr/bin/env python3
"""Prepare PBR maps, torn family poster RGBA + matching torn scrap clue, and decals."""
import glob
import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

ART_DIR = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/5370e1cc-af12-4f20-a246-5a10d06ca223"
OUT_DIR = "/home/antigravity/the_torn_frame/assets/textures"
os.makedirs(OUT_DIR, exist_ok=True)


def latest(prefix: str) -> str:
    matches = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_*.jpg")))
    if not matches:
        matches = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_*.png")))
    if not matches:
        raise FileNotFoundError(f"No image matching {prefix}")
    return matches[-1]


def make_normal_and_roughness(img: Image.Image, out_prefix: str, strength: float = 2.5,
                              rough_base: float = 0.72, rough_var: float = 0.22,
                              invert_rough: bool = False):
    gray = np.asarray(img.convert("L"), dtype=np.float32) / 255.0
    # Periodic central differences for seamless tiling
    gx = (np.roll(gray, -1, axis=1) - np.roll(gray, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(gray, -1, axis=0) - np.roll(gray, 1, axis=0)) * 0.5 * strength
    nz = np.ones_like(gray)
    norm = np.sqrt(gx * gx + gy * gy + nz * nz) + 1e-8
    nx = (-gx / norm) * 0.5 + 0.5
    ny = (gy / norm) * 0.5 + 0.5
    nz_u = (nz / norm) * 0.5 + 0.5
    nmap = np.stack([nx, ny, nz_u], axis=-1)
    Image.fromarray(np.clip(nmap * 255.0, 0, 255).astype(np.uint8), "RGB").save(
        os.path.join(OUT_DIR, f"{out_prefix}_normal.png")
    )
    h = (1.0 - gray) if invert_rough else gray
    r = np.clip(rough_base + (h - 0.5) * rough_var, 0.08, 0.98)
    Image.fromarray((r * 255.0).astype(np.uint8), "L").save(
        os.path.join(OUT_DIR, f"{out_prefix}_rough.png")
    )


def save_pbr(prefix: str, out_name: str, size: int = 1024, strength: float = 3.0,
             rough_base: float = 0.72, rough_var: float = 0.25, invert_rough: bool = False,
             darken: float = 1.0):
    img = Image.open(latest(prefix)).convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    if darken != 1.0:
        img = ImageEnhance.Brightness(img).enhance(darken)
    img.save(os.path.join(OUT_DIR, f"{out_name}_albedo.png"))
    make_normal_and_roughness(img, out_name, strength, rough_base, rough_var, invert_rough)
    print(f"Saved PBR set: {out_name}")


def tear_edge_x(y_norm: float, rng: random.Random, seed_pts):
    # Piecewise linear interpolation + multi-octave jagged fiber noise
    x = np.interp(y_norm, [p[0] for p in seed_pts], [p[1] for p in seed_pts])
    x += 0.018 * math.sin(y_norm * 19.0 + 0.4)
    x += 0.009 * math.sin(y_norm * 53.0 + 1.7)
    x += 0.004 * math.sin(y_norm * 121.0 + 0.9)
    x += rng.uniform(-0.0035, 0.0035)
    return x


def make_torn_poster_and_scrap():
    rng = random.Random(42)
    full = Image.open(latest("family_poster_full")).convert("RGB")
    full = full.resize((768, 1024), Image.Resampling.LANCZOS)
    # Age it slightly for vintage poster feel
    full = ImageEnhance.Color(full).enhance(0.84)
    full = ImageEnhance.Contrast(full).enhance(1.06)
    arr = np.asarray(full, dtype=np.float32)
    h, w, _ = arr.shape

    # Add subtle vintage border & warm yellowing around edges
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    xn = xx / w
    yn = yy / h
    edge_dist = np.minimum(np.minimum(xn, 1.0 - xn), np.minimum(yn, 1.0 - yn))
    vig = np.clip(1.0 - 0.30 * np.exp(-edge_dist * 10.0), 0.72, 1.0)
    arr[:, :, 0] = np.clip(arr[:, :, 0] * (0.98 + 0.06 * (1.0 - vig)) * vig + 10.0 * (1.0 - vig), 0, 255)
    arr[:, :, 1] = np.clip(arr[:, :, 1] * (0.96 + 0.03 * (1.0 - vig)) * vig + 6.0 * (1.0 - vig), 0, 255)
    arr[:, :, 2] = np.clip(arr[:, :, 2] * (0.89) * vig, 0, 255)

    # Save thin vintage cream border around intact photo before tearing
    aged = Image.fromarray(arr.astype(np.uint8), "RGB")
    bordered = aged.copy()
    draw_b = ImageDraw.Draw(bordered)
    draw_b.rectangle([0, 0, w - 1, h - 1], outline=(228, 214, 184), width=18)
    # Save reference copy (just for debug/verification artifact)
    bordered.save(os.path.join(OUT_DIR, "family_poster_aged_ref.png"))

    # Add subtle horizontal/vertical fold creases across the poster
    fold = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fold)
    fd.line([(0, h // 2), (w, h // 2 + 8)], fill=(235, 224, 198, 70), width=4)
    fd.line([(0, h // 2 + 4), (w, h // 2 + 12)], fill=(30, 22, 14, 55), width=2)
    bordered = Image.alpha_composite(bordered.convert("RGBA"), fold).convert("RGB")
    b_arr = np.asarray(bordered, dtype=np.float32)

    # Jagged vertical-diagonal tear down the middle-right so the left ~57% stays:
    # keeps left girls, left parents, grandfather seated — tears off grandmother's right side, right uncle/aunt, and boy holding compass!
    tear_pts = [
        (0.00, 0.59),
        (0.18, 0.54),
        (0.36, 0.61),
        (0.55, 0.52),
        (0.74, 0.56),
        (0.88, 0.49),
        (1.00, 0.53),
    ]
    tear_curve = np.array([tear_edge_x(y / float(h - 1), rng, tear_pts) for y in range(h)])

    # Mask for LEFT HALF (posted on bulletin board)
    mask_left = np.zeros((h, w), dtype=np.float32)
    fiber_left = np.zeros((h, w), dtype=np.float32)
    for y in range(h):
        tx = int(tear_curve[y] * w)
        mask_left[y, :max(0, tx)] = 1.0
        # White torn paper fibers strip (6-14 px inside tear edge)
        fw = rng.randint(5, 13)
        fiber_left[y, max(0, tx - fw):max(0, tx)] = 1.0

    # Extra ripped missing chunk at bottom-left corner? Keep left mostly intact for impact.
    # Composite paper fibers onto left half
    left_rgb = b_arr.copy()
    fiber_noise = np.random.default_rng(7).uniform(0.86, 1.0, (h, w, 1))
    paper_col = np.array([232.0, 222.0, 200.0]) * fiber_noise
    left_rgb = left_rgb * (1.0 - fiber_left[:, :, None] * 0.90) + paper_col * (fiber_left[:, :, None] * 0.90)
    # Soft darkened shadow lip right along inside edge of tear
    left_rgba = np.dstack([np.clip(left_rgb, 0, 255), mask_left * 255.0]).astype(np.uint8)
    Image.fromarray(left_rgba, "RGBA").save(os.path.join(OUT_DIR, "family_poster_half.png"))

    # Also save the exact torn RIGHT scrap piece found at Site 04!
    # The scrap sits between the main tear line (from y=0.53 to y=0.88) and a ragged outer rip,
    # capturing part of the right saree + carved chair + THE BOY HOLDING THE BRASS COMPASS!
    scrap_right_pts = [
        (0.50, 0.94),
        (0.62, 0.96),
        (0.75, 0.93),
        (0.89, 0.95),
        (0.98, 0.90),
    ]
    y_min = int(0.49 * h)
    y_max = int(0.94 * h)
    rng_s = random.Random(99)
    mask_scrap = np.zeros((h, w), dtype=np.float32)
    fiber_scrap = np.zeros((h, w), dtype=np.float32)
    for y in range(y_min, y_max):
        yn_i = y / float(h - 1)
        x_l = int(tear_curve[y] * w) - 1
        x_r = int(tear_edge_x(yn_i, rng_s, scrap_right_pts) * w)
        # Jagged diagonal top & bottom rips so neither edge looks machine-cut
        if y < y_min + 58:
            # Irregular ripped peak across top
            frac_t = 1.0 - (y - y_min) / 58.0
            x_l = max(x_l, int(tear_curve[y] * w + frac_t * 210 + 18 * math.sin(y * 0.28)))
        if y > y_max - 36:
            frac_b = (y - (y_max - 36)) / 36.0
            x_r = min(x_r, int(0.94 * w - frac_b * 180 + 14 * math.sin(y * 0.31)))
        if x_r > x_l:
            mask_scrap[y, max(0, x_l):min(w, x_r)] = 1.0
            fw_l = rng_s.randint(5, 13)
            fw_r = rng_s.randint(4, 10)
            fiber_scrap[y, max(0, x_l):min(w, x_l + fw_l)] = 1.0
            fiber_scrap[y, max(0, x_r - fw_r):min(w, x_r)] = 1.0
            if y < y_min + 14 or y > y_max - 12:
                fiber_scrap[y, max(0, x_l):min(w, x_r)] = 1.0

    scrap_rgb = b_arr.copy()
    # Slight rain-damp darkening & mud corner on Site 04 scrap
    damp_grad = np.clip((yn - 0.55) * 1.4, 0.0, 1.0)
    scrap_rgb *= (0.86 - 0.12 * damp_grad[:, :, None])
    scrap_rgb = scrap_rgb * (1.0 - fiber_scrap[:, :, None] * 0.92) + paper_col * (fiber_scrap[:, :, None] * 0.92)
    scrap_rgba = np.dstack([np.clip(scrap_rgb, 0, 255), mask_scrap * 255.0]).astype(np.uint8)
    # Crop tightly around the scrap for clean 3D clue prop + crisp UI view
    ys, xs = np.where(mask_scrap > 0.5)
    pad = 10
    crop_box = (max(0, int(xs.min()) - pad), max(0, int(ys.min()) - pad),
                min(w, int(xs.max()) + pad), min(h, int(ys.max()) + pad))
    scrap_img = Image.fromarray(scrap_rgba, "RGBA").crop(crop_box)
    scrap_img.save(os.path.join(OUT_DIR, "torn_scrap_clue.png"))

    # Also save a matched reveal preview texture (poster half + scrap placed right beside it on cork)
    print(f"Saved family_poster_half.png and torn_scrap_clue.png (crop {crop_box}, size {scrap_img.size})")


def make_caution_tape():
    tw, th = 1024, 128
    img = Image.new("RGB", (tw, th), (218, 174, 34))
    draw = ImageDraw.Draw(img)
    # Black diagonal border bands
    for x in range(-th, tw + th, 64):
        draw.polygon([(x, 0), (x + 28, 0), (x + 28 + 18, 18), (x + 18, 18)], fill=(22, 22, 22))
        draw.polygon([(x, th - 18), (x + 28, th - 18), (x + 28 + 18, th), (x + 18, th)], fill=(22, 22, 22))
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 48)
    except Exception:
        font = ImageFont.load_default()
    text = "CAUTION • DO NOT CROSS •   " * 2
    draw.text((16, 36), text, fill=(22, 20, 18), font=font)
    # Subtle grime
    rng = np.random.default_rng(12)
    arr = np.asarray(img, dtype=np.float32) * rng.uniform(0.84, 1.0, (th, tw, 1))
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT_DIR, "caution_tape.png"))
    print("Saved caution_tape.png")


def make_evidence_markers():
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 190)
        small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
    except Exception:
        font = ImageFont.load_default()
        small = font
    for num in ("01", "02", "03"):
        img = Image.new("RGB", (256, 320), (228, 184, 30))
        d = ImageDraw.Draw(img)
        d.rectangle([10, 10, 246, 310], outline=(24, 22, 18), width=6)
        d.text((18, 22), "EVIDENCE", fill=(28, 26, 20), font=small)
        d.text((12, 84), num, fill=(18, 16, 14), font=font)
        # Subtle dirt
        arr = np.asarray(img, dtype=np.float32)
        arr *= np.random.default_rng(int(num)).uniform(0.86, 1.0, (320, 256, 1))
        Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(
            os.path.join(OUT_DIR, f"evidence_marker_{num}.png")
        )
    print("Saved evidence markers")


def make_paper_notes():
    # Sticky note / typed police report cards for bulletin board
    try:
        f_title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", 26)
        f_body = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 20)
    except Exception:
        f_title = ImageFont.load_default()
        f_body = f_title

    # Case memo sheet
    memo = Image.new("RGB", (512, 640), (226, 218, 198))
    d = ImageDraw.Draw(memo)
    d.rectangle([20, 20, 492, 620], outline=(165, 152, 128), width=2)
    d.text((40, 44), "CASE FILE #04-B", fill=(138, 28, 24), font=f_title)
    d.line([(40, 82), (470, 82)], fill=(90, 78, 62), width=2)
    lines = [
        "SITE: OLD BANYAN LANE",
        "TIME: 23:14 HRS",
        "STATUS: ROUTINE CALL",
        "",
        "- Side gate forced open",
        "- Brass locker key found",
        "- Damp photo scrap near",
        "  crate #2 (unidentified)",
        "",
        "NOTE:",
        "Compare torn paper stock",
        "against archived files",
        "on back wall board.",
        "",
        "    -- Det. R. Verma",
    ]
    y = 112
    for ln in lines:
        d.text((44, y), ln, fill=(38, 34, 28), font=f_body)
        y += 32
    arr = np.asarray(memo, dtype=np.float32) * np.random.default_rng(5).uniform(0.92, 1.0, (640, 512, 1))
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT_DIR, "case_memo.png"))

    # Yellow sticky note
    sticky = Image.new("RGB", (256, 256), (224, 204, 118))
    sd = ImageDraw.Draw(sticky)
    sd.text((22, 34), "WHO RIPPED", fill=(36, 30, 24), font=f_title)
    sd.text((22, 74), "THIS??", fill=(138, 28, 24), font=f_title)
    sd.text((22, 140), "Check archive", fill=(42, 36, 28), font=f_body)
    sd.text((22, 172), "box 1994.", fill=(42, 36, 28), font=f_body)
    sticky.save(os.path.join(OUT_DIR, "sticky_note.png"))

    # Polaroid photo prop for board
    pol = Image.new("RGB", (320, 380), (232, 228, 216))
    pd = ImageDraw.Draw(pol)
    pd.rectangle([20, 22, 300, 302], fill=(28, 38, 48))
    # Silhouette of gate + amber lamp glow
    for r in range(95, 0, -3):
        c = (min(255, int(28 + (95 - r) * 1.9)), min(255, int(38 + (95 - r) * 1.2)), int(48 + (95 - r) * 0.2))
        pd.ellipse([160 - r, 110 - r, 160 + r, 110 + r], fill=c)
    pd.rectangle([20, 220, 300, 302], fill=(16, 18, 22))
    for gx in range(44, 290, 28):
        pd.rectangle([gx, 120, gx + 7, 260], fill=(12, 14, 16))
    pd.rectangle([40, 120, 285, 130], fill=(12, 14, 16))
    pd.text((34, 326), "BANYAN LANE GATE", fill=(48, 44, 38), font=f_body)
    pol.save(os.path.join(OUT_DIR, "polaroid_gate.png"))
    print("Saved paper notes & polaroid")


def make_other_textures():
    # Vintage rug
    Image.open(latest("vintage_rug_tex")).convert("RGB").resize((1024, 680), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "vintage_rug.png")
    )
    # Vintage city map
    Image.open(latest("vintage_map_tex")).convert("RGB").resize((1024, 768), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "vintage_map.png")
    )
    # Window rainy night view
    Image.open(latest("night_window_view")).convert("RGB").resize((1024, 768), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "night_window_view.png")
    )
    # Android App Icon
    Image.open(latest("game_icon_tex")).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "app_icon.png")
    )
    print("Saved rug, map, window view, and app icon")


def main():
    save_pbr("wet_cobble_tex", "wet_cobble", 1024, strength=4.0, rough_base=0.40, rough_var=0.38, invert_rough=False, darken=0.88)
    save_pbr("aged_brick_tex", "aged_brick", 1024, strength=4.5, rough_base=0.84, rough_var=0.18, invert_rough=True, darken=0.85)
    save_pbr("walnut_wood_tex", "walnut_wood", 1024, strength=2.6, rough_base=0.48, rough_var=0.22, invert_rough=True, darken=0.92)
    save_pbr("corkboard_tex", "corkboard", 1024, strength=3.0, rough_base=0.90, rough_var=0.12, invert_rough=True, darken=0.90)
    save_pbr("crate_wood_tex", "crate_wood", 1024, strength=3.5, rough_base=0.82, rough_var=0.16, invert_rough=True, darken=0.88)
    save_pbr("office_plaster_tex", "office_plaster", 1024, strength=2.2, rough_base=0.86, rough_var=0.14, invert_rough=True, darken=0.72)
    make_torn_poster_and_scrap()
    make_caution_tape()
    make_evidence_markers()
    make_paper_notes()
    make_other_textures()
    print("All textures generated successfully!")


if __name__ == "__main__":
    main()
