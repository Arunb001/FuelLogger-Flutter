"""Generate Play Store framed screenshots (1080x1920) and Login-themed feature graphic (1024x500).

Reads raw 1440x2938 screenshots from ``store_assets/screenshots/user_inputs/`` without
modifying any source file, removes the DEV-only Guest button from ``Login.jpg`` in-memory
while shifting ``Create account`` upward, and outputs:
  - ``store_assets/screenshots/01_home.png`` .. ``06_login.png`` (1080x1920)
  - ``store_assets/feature_graphic_1024x500.png`` (1024x500)
"""

import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(BASE_DIR)
INPUT_DIR = os.path.join(BASE_DIR, "screenshots", "user_inputs")
OUT_SCREENSHOTS_DIR = os.path.join(BASE_DIR, "screenshots")
FONTS_DIR = os.path.join(REPO_ROOT, "assets", "fonts")
FEATURE_GRAPHIC_OUT = os.path.join(BASE_DIR, "feature_graphic_1024x500.png")

TARGET_W, TARGET_H = 1080, 1920
FG_W, FG_H = 1024, 500

# Tadren Cockpit Matte Carbon + Signal Red palette (from lib/theme/app_theme.dart)
MATTE_CARBON = (0, 0, 0)
SURFACE_CARD = (14, 14, 18)
SURFACE_ELEVATED = (23, 23, 29)
SUBTLE_BORDER = (27, 27, 34)
CHASSIS_OUTER = (30, 30, 38)
CHASSIS_RIM = (56, 56, 68)
CHASSIS_BEZEL = (7, 7, 10)
SIGNAL_RED = (230, 57, 70)
TEXT_PRIMARY = (255, 255, 255)
TEXT_SECONDARY = (182, 182, 190)
CREAM_WHITE = (244, 244, 240)


def load_font(filename: str, size: int) -> ImageFont.FreeTypeFont:
    path = os.path.join(FONTS_DIR, filename)
    if os.path.exists(path):
        return ImageFont.truetype(path, size)
    return ImageFont.truetype("arialbd.ttf", size)


def measure_tracked_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    tracking: float = 0.0,
) -> tuple[int, int, int, int]:
    """Return (width, height, min_y_offset, max_y_offset) for tracked single-line text."""
    if not text:
        return 0, 0, 0, 0
    x_cursor = 0.0
    min_y = 10**6
    max_y = -(10**6)
    first_left = None
    last_right = 0.0
    for idx, ch in enumerate(text):
        bbox = draw.textbbox((0, 0), ch, font=font)
        adv = draw.textlength(ch, font=font)
        if first_left is None:
            first_left = bbox[0]
        min_y = min(min_y, bbox[1])
        max_y = max(max_y, bbox[3])
        last_right = max(last_right, x_cursor + bbox[2])
        x_cursor += adv + (tracking if idx < len(text) - 1 else 0.0)
    total_w = int(round(max(x_cursor, last_right) - (first_left or 0)))
    return total_w, int(max_y - min_y), int(min_y), int(max_y)


def draw_tracked_text(
    draw: ImageDraw.ImageDraw,
    xy: tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: tuple[int, ...],
    tracking: float = 0.0,
) -> None:
    """Draw single-line text with custom per-character tracking."""
    x_cursor, y = xy
    for idx, ch in enumerate(text):
        draw.text((x_cursor, y), ch, font=font, fill=fill)
        adv = draw.textlength(ch, font=font)
        x_cursor += adv + (tracking if idx < len(text) - 1 else 0.0)


def fit_font(
    draw: ImageDraw.ImageDraw,
    text: str,
    font_file: str,
    start_size: int,
    max_width: int,
    tracking: float = 0.0,
    min_size: int = 20,
) -> ImageFont.FreeTypeFont:
    size = start_size
    while size > min_size:
        font = load_font(font_file, size)
        w, _, _, _ = measure_tracked_text(draw, text, font, tracking=tracking)
        if w <= max_width:
            return font
        size -= 2
    return load_font(font_file, min_size)


def add_radial_glow(
    arr: np.ndarray,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    color: tuple[int, int, int],
    intensity: float,
) -> None:
    """Add a smooth elliptical radial glow onto an RGB float32 array in-place."""
    h, w, _ = arr.shape
    yy, xx = np.ogrid[:h, :w]
    dist2 = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    falloff = np.exp(-2.6 * dist2) * intensity
    for c in range(3):
        arr[:, :, c] += color[c] * falloff


def clean_login_screenshot(img: Image.Image) -> Image.Image:
    """Remove 'Continue as Guest (Offline)' from 1440x2938 Login.jpg and shift 'Create account' up.

    Verified coordinates on user_inputs/Login.jpg (1440x2938):
      - Continue with Google: y=2042..2223
      - Continue with Email:  y=2262..2444
      - Continue as Guest:    y=2483..2657
      - Create account text:  y=2755..2786, x=575..864
    Background below y=2445 outside the Guest pill and Create account text is pure #000000.
    """
    arr = np.array(img.convert("RGB"), dtype=np.uint8)
    h, w, _ = arr.shape
    if (w, h) != (1440, 2938):
        raise ValueError(f"Expected Login.jpg 1440x2938, got {(w, h)}")

    # Extract 'Create account' text strip with clean zeroing of <=3 JPEG noise
    src_y0, src_y1 = 2748, 2794
    src_x0, src_x1 = 560, 880
    ca_patch = arr[src_y0:src_y1, src_x0:src_x1].copy()
    noise_mask = ca_patch.max(axis=2) <= 3
    ca_patch[noise_mask] = 0

    # Erase Guest pill (y=2470..2670) and old Create account + remaining bottom region (pure #000000)
    arr[2465:h, :, :] = 0

    # Paste 'Create account' ~96px below 'Continue with Email' bottom (y=2444), matching native
    # SizedBox(height: 8) + TextButton vertical centering offset (2755 - 2657 = 98px).
    dst_y0 = 2536
    dst_y1 = dst_y0 + (src_y1 - src_y0)
    arr[dst_y0:dst_y1, src_x0:src_x1] = ca_patch

    return Image.fromarray(arr, mode="RGB")


def make_rounded_mask(size: tuple[int, int], radius: int, supersample: int = 4) -> Image.Image:
    w, h = size
    mask_hi = Image.new("L", (w * supersample, h * supersample), 0)
    d = ImageDraw.Draw(mask_hi)
    d.rounded_rectangle(
        [0, 0, w * supersample - 1, h * supersample - 1],
        radius=radius * supersample,
        fill=255,
    )
    return mask_hi.resize((w, h), Image.Resampling.LANCZOS)


def build_framed_screenshot(spec: dict) -> Image.Image:
    """Render one 1080x1920 Tadren Cockpit Play Store screenshot."""
    ss = 2  # 2x supersampling for background, chassis & crisp typography
    cw, ch = TARGET_W * ss, TARGET_H * ss

    # 1. Matte Carbon background with subtle upper-right Signal Red radial cockpit glow
    bg_f = np.zeros((ch, cw, 3), dtype=np.float32)
    add_radial_glow(bg_f, cx=cw * 0.72, cy=ch * 0.10, rx=cw * 0.65, ry=ch * 0.28, color=SIGNAL_RED, intensity=0.11)
    add_radial_glow(bg_f, cx=cw * 0.50, cy=ch * 0.52, rx=cw * 0.52, ry=ch * 0.34, color=SIGNAL_RED, intensity=0.055)
    canvas_hi = Image.fromarray(np.clip(bg_f, 0, 255).astype(np.uint8), mode="RGB")
    draw_hi = ImageDraw.Draw(canvas_hi)

    # Subtle diagonal telemetry lines sweeping from top-right (Login.jpg motif)
    draw_hi.line(
        [(int(cw * 1.04), int(ch * 0.015)), (int(cw * 0.58), int(ch * 0.29))],
        fill=(22, 22, 28),
        width=2,
    )
    draw_hi.line(
        [(int(cw * 1.04), int(ch * 0.048)), (int(cw * 0.63), int(ch * 0.31))],
        fill=(56, 17, 20),
        width=2,
    )

    # 2. Header typography (Eyebrow pill + Title + Subtitle)
    eyebrow_text = spec["eyebrow"].upper()
    title_text = spec["title"]
    sub_text = spec["sub"]

    f_eye = load_font("JetBrainsMono-Bold.ttf", 19 * ss)
    eye_tracking = 2.6 * ss
    eye_w, eye_h, eye_min_y, _ = measure_tracked_text(draw_hi, eyebrow_text, f_eye, tracking=eye_tracking)

    dot_d = 8 * ss
    dot_gap = 10 * ss
    pad_x = 18 * ss
    pad_y = 9 * ss
    pill_w = pad_x * 2 + dot_d + dot_gap + eye_w
    pill_h = pad_y * 2 + eye_h
    pill_x0 = (cw - pill_w) // 2
    pill_y0 = 64 * ss

    draw_hi.rounded_rectangle(
        [pill_x0, pill_y0, pill_x0 + pill_w, pill_y0 + pill_h],
        radius=pill_h // 2,
        fill=(14, 14, 18),
        outline=(44, 24, 28),
        width=max(1, ss),
    )
    dot_x0 = pill_x0 + pad_x
    dot_y0 = pill_y0 + (pill_h - dot_d) // 2
    draw_hi.ellipse([dot_x0, dot_y0, dot_x0 + dot_d, dot_y0 + dot_d], fill=SIGNAL_RED)

    eye_x = dot_x0 + dot_d + dot_gap
    eye_y = pill_y0 + (pill_h - eye_h) // 2 - eye_min_y
    draw_tracked_text(draw_hi, (eye_x, eye_y), eyebrow_text, f_eye, fill=SIGNAL_RED, tracking=eye_tracking)

    # Main Title
    f_title = fit_font(
        draw_hi,
        title_text,
        "SpaceGrotesk-Bold.ttf",
        start_size=54 * ss,
        max_width=940 * ss,
        tracking=-0.8 * ss,
    )
    t_w, _, t_min_y, _ = measure_tracked_text(draw_hi, title_text, f_title, tracking=-0.8 * ss)
    t_x = (cw - t_w) // 2
    t_y = 122 * ss - t_min_y
    draw_tracked_text(draw_hi, (t_x, t_y), title_text, f_title, fill=TEXT_PRIMARY, tracking=-0.8 * ss)

    # Subtitle
    f_sub = fit_font(
        draw_hi,
        sub_text,
        "SpaceGrotesk-Medium.ttf",
        start_size=26 * ss,
        max_width=950 * ss,
        tracking=0.0,
    )
    s_w, _, s_min_y, _ = measure_tracked_text(draw_hi, sub_text, f_sub, tracking=0.0)
    s_x = (cw - s_w) // 2
    s_y = 196 * ss - s_min_y
    draw_tracked_text(draw_hi, (s_x, s_y), sub_text, f_sub, fill=TEXT_SECONDARY, tracking=0.0)

    # 3. Phone chassis geometry (at 2x, then downscale before pasting sharp screen)
    screen_w_1x = 766
    screen_h_1x = 1562  # matches 1440x2938 aspect ratio (<0.06% diff)
    bezel_1x = 14
    frame_w_1x = screen_w_1x + bezel_1x * 2
    frame_h_1x = screen_h_1x + bezel_1x * 2
    frame_x0_1x = (TARGET_W - frame_w_1x) // 2
    frame_y0_1x = 286

    fx0, fy0 = frame_x0_1x * ss, frame_y0_1x * ss
    fw, fh = frame_w_1x * ss, frame_h_1x * ss

    # Soft chassis drop shadow
    shadow_layer = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow_layer)
    sd.rounded_rectangle(
        [fx0 - 10 * ss, fy0 + 14 * ss, fx0 + fw + 10 * ss, fy0 + fh + 26 * ss],
        radius=42 * ss,
        fill=(0, 0, 0, 190),
    )
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(radius=22 * ss))
    canvas_hi_rgba = canvas_hi.convert("RGBA")
    canvas_hi_rgba = Image.alpha_composite(canvas_hi_rgba, shadow_layer)
    draw_hi = ImageDraw.Draw(canvas_hi_rgba)

    # Side hardware buttons (subtle titanium volume/power rockers on right edge)
    btn_x0 = fx0 + fw - 2 * ss
    draw_hi.rounded_rectangle([btn_x0, fy0 + 230 * ss, btn_x0 + 5 * ss, fy0 + 340 * ss], radius=2 * ss, fill=CHASSIS_RIM)
    draw_hi.rounded_rectangle([btn_x0, fy0 + 380 * ss, btn_x0 + 5 * ss, fy0 + 460 * ss], radius=2 * ss, fill=CHASSIS_RIM)

    # Outer titanium rim & inner pure black screen bezel
    draw_hi.rounded_rectangle(
        [fx0, fy0, fx0 + fw, fy0 + fh],
        radius=36 * ss,
        fill=CHASSIS_OUTER,
        outline=CHASSIS_RIM,
        width=max(2, int(1.5 * ss)),
    )
    draw_hi.rounded_rectangle(
        [fx0 + 4 * ss, fy0 + 4 * ss, fx0 + fw - 4 * ss, fy0 + fh - 4 * ss],
        radius=32 * ss,
        fill=CHASSIS_BEZEL,
    )

    # Downscale studio canvas & chassis cleanly to 1080x1920 BEFORE pasting 1x screen
    canvas_1x = canvas_hi_rgba.convert("RGB").resize((TARGET_W, TARGET_H), Image.Resampling.LANCZOS)

    # 4. Load & paste sharp app screenshot inside rounded screen mask
    src_path = os.path.join(INPUT_DIR, spec["input"])
    app_img = Image.open(src_path).convert("RGB")
    if spec.get("clean_guest"):
        app_img = clean_login_screenshot(app_img)

    app_scaled = app_img.resize((screen_w_1x, screen_h_1x), Image.Resampling.LANCZOS)
    screen_mask = make_rounded_mask((screen_w_1x, screen_h_1x), radius=22, supersample=4)
    sx0 = frame_x0_1x + bezel_1x
    sy0 = frame_y0_1x + bezel_1x
    canvas_1x.paste(app_scaled, (sx0, sy0), mask=screen_mask)

    # Hairline inner screen rim so pure #000000 UI blends crisply without hard cut
    rim_layer = Image.new("RGBA", (TARGET_W, TARGET_H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim_layer)
    rd.rounded_rectangle(
        [sx0, sy0, sx0 + screen_w_1x - 1, sy0 + screen_h_1x - 1],
        radius=22,
        outline=(36, 36, 46, 150),
        width=1,
    )
    final_img = Image.alpha_composite(canvas_1x.convert("RGBA"), rim_layer).convert("RGB")
    return final_img


def build_feature_graphic() -> Image.Image:
    """Generate Login-themed 1024x500 Tadren Play Store feature graphic."""
    ss = 4  # 4x supersampling for razor-sharp diagonal lines, emblem & typography
    cw, ch = FG_W * ss, FG_H * ss

    # 1. Pure Matte Carbon (#000000) with subtle Signal Red telemetry ambiance
    bg_f = np.zeros((ch, cw, 3), dtype=np.float32)
    add_radial_glow(bg_f, cx=cw * 0.21, cy=ch * 0.50, rx=cw * 0.26, ry=ch * 0.52, color=SIGNAL_RED, intensity=0.105)
    add_radial_glow(bg_f, cx=cw * 0.88, cy=ch * 0.14, rx=cw * 0.34, ry=ch * 0.45, color=SIGNAL_RED, intensity=0.065)
    canvas = Image.fromarray(np.clip(bg_f, 0, 255).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(canvas)

    # 2. Architectural TADREN watermark matching LoginView (_MinimalTelemetryPainter)
    f_wm = load_font("SpaceGrotesk-Bold.ttf", 190 * ss)
    wm_color = (11, 11, 13)
    draw.text((22 * ss, 10 * ss), "TAD", font=f_wm, fill=wm_color)
    draw.text((22 * ss, 184 * ss), "REN", font=f_wm, fill=wm_color)

    # Subtle dark cockpit telemetry grid accents on the right third (low contrast so lockup dominates)
    grid_color = (12, 12, 16)
    for gx in range(int(cw * 0.68), cw, 48 * ss):
        draw.line([(gx, 0), (gx, ch)], fill=grid_color, width=max(1, ss))
    for gy in range(44 * ss, ch, 48 * ss):
        draw.line([(int(cw * 0.64), gy), (cw, gy)], fill=grid_color, width=max(1, ss))

    # 3. Diagonal dark & Signal Red (#E63946) telemetry track lines matching Login.jpg
    # Sweeping from upper-right edge toward lower-center-right
    t1_a, t1_b = (int(cw * 1.03), int(ch * -0.04)), (int(cw * 0.64), int(ch * 1.04))
    t2_a, t2_b = (int(cw * 1.05), int(ch * 0.10)), (int(cw * 0.70), int(ch * 1.04))
    t3_a, t3_b = (int(cw * 1.05), int(ch * 0.25)), (int(cw * 0.76), int(ch * 1.04))
    draw.line([t1_a, t1_b], fill=(24, 24, 31), width=int(1.6 * ss))
    draw.line([t2_a, t2_b], fill=(82, 21, 26), width=int(1.8 * ss))
    draw.line([t3_a, t3_b], fill=(44, 14, 17), width=int(1.2 * ss))

    # Signal Red cockpit telemetry dot placed directly ON the Signal Red track line (t=0.42)
    t_dot = 0.42
    dot_cx = int(round(t2_a[0] + (t2_b[0] - t2_a[0]) * t_dot))
    dot_cy = int(round(t2_a[1] + (t2_b[1] - t2_a[1]) * t_dot))
    ring_r = int(9.5 * ss)
    dot_r = int(4.5 * ss)
    draw.ellipse(
        [dot_cx - ring_r, dot_cy - ring_r, dot_cx + ring_r, dot_cy + ring_r],
        fill=(0, 0, 0),
        outline=(92, 24, 30),
        width=int(1.4 * ss),
    )
    draw.ellipse([dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r], fill=SIGNAL_RED)

    # 4. Crisp Tadren logo badge (Login.jpg rounded-square #0E0E12 card + #24242E border)
    badge_size = 212 * ss
    badge_x0 = 88 * ss
    badge_y0 = (ch - badge_size) // 2
    badge_r = 46 * ss

    draw.rounded_rectangle(
        [badge_x0, badge_y0, badge_x0 + badge_size, badge_y0 + badge_size],
        radius=badge_r,
        fill=SURFACE_CARD,
        outline=(36, 36, 46),
        width=int(1.8 * ss),
    )

    fg_path = os.path.join(BASE_DIR, "master_1024_transparent_foreground.png")
    if os.path.exists(fg_path):
        fg_raw = Image.open(fg_path).convert("RGBA")
        bbox = fg_raw.getbbox()
        if bbox:
            fg_crop = fg_raw.crop(bbox)
        else:
            fg_crop = fg_raw
        target_logo_h = int(badge_size * 0.68)
        scale = target_logo_h / fg_crop.height
        target_logo_w = int(round(fg_crop.width * scale))
        fg_resized = fg_crop.resize((target_logo_w, target_logo_h), Image.Resampling.LANCZOS)
        lx = badge_x0 + (badge_size - target_logo_w) // 2
        ly = badge_y0 + (badge_size - target_logo_h) // 2
        canvas.paste(fg_resized, (lx, ly), mask=fg_resized.split()[3])
    else:
        icon = Image.open(os.path.join(BASE_DIR, "icon_512.png")).convert("RGBA")
        inner_pad = int(badge_size * 0.08)
        icon_s = badge_size - inner_pad * 2
        icon_resized = icon.resize((icon_s, icon_s), Image.Resampling.LANCZOS)
        icon_mask = make_rounded_mask((icon_s, icon_s), radius=badge_r - inner_pad, supersample=2)
        canvas.paste(icon_resized.convert("RGB"), (badge_x0 + inner_pad, badge_y0 + inner_pad), mask=icon_mask)

    # 5. Lockup Typography: BIKE • CAR • FLEET eyebrow, bold TADREN title, "Every run leaves a mark."
    text_x = badge_x0 + badge_size + 52 * ss

    eye_str = "BIKE • CAR • FLEET"
    f_eye = load_font("JetBrainsMono-Bold.ttf", 19 * ss)
    _, eye_h, eye_min_y, _ = measure_tracked_text(draw, eye_str, f_eye, tracking=2.6 * ss)

    title_str = "TADREN"
    f_title = load_font("SpaceGrotesk-Bold.ttf", 92 * ss)
    t_bb = draw.textbbox((0, 0), title_str, font=f_title)
    title_h = t_bb[3] - t_bb[1]
    title_min_y = t_bb[1]

    tag_str = "Every run leaves a mark."
    f_tag = load_font("SpaceGrotesk-SemiBold.ttf", 35 * ss)
    g_bb = draw.textbbox((0, 0), tag_str, font=f_tag)
    tag_h = g_bb[3] - g_bb[1]
    tag_min_y = g_bb[1]

    gap_1 = 16 * ss
    gap_2 = 16 * ss
    rule_gap = 22 * ss
    rule_h = 3 * ss
    total_block_h = eye_h + gap_1 + title_h + gap_2 + tag_h + rule_gap + rule_h
    block_y0 = (ch - total_block_h) // 2

    # Eyebrow
    draw_tracked_text(
        draw,
        (text_x, block_y0 - eye_min_y),
        eye_str,
        f_eye,
        fill=SIGNAL_RED,
        tracking=2.6 * ss,
    )

    # Bold TADREN title (native kerning preserves TA pair)
    title_y = block_y0 + eye_h + gap_1 - title_min_y
    draw.text(
        (text_x - t_bb[0], title_y),
        title_str,
        font=f_title,
        fill=TEXT_PRIMARY,
    )

    # Tagline
    tag_y = block_y0 + eye_h + gap_1 + title_h + gap_2 - tag_min_y
    draw.text(
        (text_x - g_bb[0], tag_y),
        tag_str,
        font=f_tag,
        fill=CREAM_WHITE,
    )

    # Subtle bottom hairline accent bar anchored cleanly beneath lockup
    rule_y = block_y0 + total_block_h - rule_h
    draw.rounded_rectangle(
        [text_x, rule_y, text_x + 56 * ss, rule_y + rule_h],
        radius=2 * ss,
        fill=SIGNAL_RED,
    )
    draw.rounded_rectangle(
        [text_x + 64 * ss, rule_y, text_x + 184 * ss, rule_y + 3 * ss],
        radius=2 * ss,
        fill=(38, 38, 48),
    )

    return canvas.resize((FG_W, FG_H), Image.Resampling.LANCZOS)


def main() -> None:
    os.makedirs(OUT_SCREENSHOTS_DIR, exist_ok=True)

    shots = [
        {
            "input": "Home.jpg",
            "out": "01_home.png",
            "eyebrow": "COCKPIT TELEMETRY",
            "title": "Live Mileage & Fleet Pulse",
            "sub": "Cycle-accurate km/L, cost per km & live trends",
        },
        {
            "input": "Log.jpg",
            "out": "02_log.png",
            "eyebrow": "ONE-TAP ENTRY",
            "title": "Fuel, Service & Trip Logging",
            "sub": "Full or partial fills, maintenance & trip expenses",
        },
        {
            "input": "Insights.jpg",
            "out": "03_insights.png",
            "eyebrow": "DEEP ANALYTICS",
            "title": "Fuel, Service & Trip Insights",
            "sub": "Grade comparison, mileage curves & running cost",
        },
        {
            "input": "Marks.jpg",
            "out": "04_marks.png",
            "eyebrow": "UNIFIED TIMELINE",
            "title": "Every Run Leaves a Mark",
            "sub": "Chronological feed of fills, services & trips",
        },
        {
            "input": "Utilities.jpg",
            "out": "05_utilities.png",
            "eyebrow": "GLOVEBOX BAY",
            "title": "Glovebox, Cards & Reports",
            "sub": "Fuel cards, PUC, insurance, permits, PDF & CSV",
        },
        {
            "input": "Login.jpg",
            "out": "06_login.png",
            "eyebrow": "PRIVATE & SYNCED",
            "title": "Cloud Sync Across Devices",
            "sub": "Sign in with Google or Email with private backup",
            "clean_guest": True,
        },
    ]

    for spec in shots:
        rendered = build_framed_screenshot(spec)
        out_path = os.path.join(OUT_SCREENSHOTS_DIR, spec["out"])
        rendered.save(out_path, "PNG", optimize=True)
        print(f"Generated screenshot: {out_path} | Size: {rendered.size}")

    fg = build_feature_graphic()
    fg.save(FEATURE_GRAPHIC_OUT, "PNG", optimize=True)
    print(f"Generated feature graphic: {FEATURE_GRAPHIC_OUT} | Size: {fg.size}")


if __name__ == "__main__":
    main()
