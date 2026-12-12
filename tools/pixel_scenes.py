"""Draws the phone's showpiece pixel art: the home wallpaper (a sky-and-sea
backdrop plus a foreground of palms and a boardwalk rail), the six app
icons and a sunset picture for each property. Everything is drawn in code
on a pixel grid and saved to assets/pixel/. The game shows it at 2 screen
units per art pixel. Run:

    python3 tools/pixel_scenes.py [--preview]
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pixel_kit import Art, bezier, mix, rgba, seeded  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "pixel"
PIXEL_FONT = ROOT / "assets" / "fonts" / "miami_pixel.ttf"

# Palette ------------------------------------------------------------------
NIGHT_TOP = "#1b1237"
NIGHT = ["#1d1439", "#21173f", "#261a47", "#2d1d51", "#35205b", "#3f2466"]
SUNSET = ["#4d2873", "#62307e", "#7c3586", "#9a3b88", "#bb4386", "#d84f80", "#ec6378", "#f97d70", "#ff986a"]
SUNSET_HEIGHTS = [16, 15, 14, 14, 14, 14, 15, 15, 16]
SUN = ["#fff6ac", "#fff09c", "#ffe48a", "#ffd47a", "#ffc06d", "#ffaa63", "#ff9460"]
CLOUD_LIGHT = "#ff9fb4"
CLOUD_MID = "#d77aa8"
CLOUD_DARK = "#8e5aa6"
FAR = ["#3d2a72", "#45307c", "#36256a"]
NEAR = ["#271b52", "#2e1f5c", "#231849"]
WINDOW = ["#4fe3e8", "#ff6fae", "#ffd36e", "#fff5e9", "#4fe3e8", "#ff6fae"]
WATER = ["#2b1d58", "#291b53", "#26194d", "#231747", "#201541", "#1d133b"]
REFLECT = ["#46d9e0", "#ff6fae", "#ffd36e", "#9d7ad6", "#5ab8f0"]
SILHOUETTE = "#150c29"
SIL_EDGE = "#24143f"
RIM = "#6a2e6a"
RAIL = "#ff6f8a"
RAIL_DARK = "#b84a72"
POST = "#1f1238"
INK = "#0e0c17"
CREAM = "#fff5e9"


# ---------------------------------------------------------------- wallpaper
def sky(art: Art, horizon: int, rng) -> None:
    """Night at the top, sunset bands down to the horizon."""
    art.rect(0, 0, art.w, horizon, NIGHT_TOP)
    band_h = [24] * len(NIGHT)
    top_of_night = horizon - sum(SUNSET_HEIGHTS) - sum(band_h)
    art.rect(0, 0, art.w, max(0, top_of_night), NIGHT_TOP)
    y = art.bands(top_of_night, NIGHT, band_h)
    heights = SUNSET_HEIGHTS
    art.bands(y, SUNSET, heights)
    # Stars thin out towards the sunset.
    for _ in range(170):
        x = rng.randrange(art.w)
        yy = int(rng.random() ** 1.6 * (horizon - sum(SUNSET_HEIGHTS)))
        art.px(x, yy, rng.choice([CREAM, CREAM, "#ffd6f0", "#ffb38a", "#b9a6ff"]))
    for _ in range(9):
        sparkle(art, rng.randrange(6, art.w - 6), rng.randrange(8, horizon - sum(SUNSET_HEIGHTS) - 10), rng.choice([CREAM, "#ffe8a8"]))


def sparkle(art: Art, x: int, y: int, c) -> None:
    art.px(x, y, c)
    for d in (1, 2):
        alpha = 255 if d == 1 else 150
        for dx, dy in ((d, 0), (-d, 0), (0, d), (0, -d)):
            art.px(x + dx, y + dy, rgba(c, alpha) if alpha == 255 else mix(art.get(x + dx, y + dy), c, 0.55))


def sun(art: Art, cx: int, cy: int, r: int, horizon: int) -> None:
    """A synthwave sun: pale yellow to orange, cut by stripes that widen
    towards the bottom."""
    top = cy - r
    for dy in range(-r, r + 1):
        y = cy + dy
        if y >= horizon:
            break
        t = (dy + r) / (2 * r)
        colour = SUN[min(len(SUN) - 1, int(t * len(SUN)))]
        half = int(math.floor(math.sqrt(max(0.0, r * r - dy * dy)) + 0.4))
        art.hline(cx - half, y, half * 2 + 1, colour)
    # Stripes: start just above the middle, each gap a pixel taller than the last.
    y = cy - 4
    gap = 1
    while y < horizon:
        for k in range(gap):
            row = y + k
            if row >= horizon or row > cy + r:
                break
            dy = row - cy
            half = int(math.floor(math.sqrt(max(0.0, r * r - dy * dy)) + 0.4))
            for x in range(cx - half, cx + half + 1):
                art.px(x, row, sky_colour_at(row, horizon))
        y += gap + 4 - min(gap, 3)
        gap += 1


def sky_colour_at(y: int, horizon: int):
    heights = SUNSET_HEIGHTS
    start = horizon - sum(heights)
    if y < start:
        return NIGHT[-1]
    acc = start
    for c, h in zip(SUNSET, heights):
        acc += h
        if y < acc:
            return c
    return SUNSET[-1]


def clouds(art: Art, horizon: int, rng) -> None:
    rows = list(range(horizon - 132, horizon - 30, 7))
    for y in rows:
        for _ in range(rng.randrange(1, 4)):
            length = rng.randrange(18, 54)
            x = rng.randrange(-10, art.w - 10)
            art.hline(x, y, length, CLOUD_LIGHT if y > horizon - 80 else CLOUD_MID)
            art.hline(x + 4, y + 1, length - 6, CLOUD_DARK if y < horizon - 80 else CLOUD_MID)
            if length > 30:
                art.hline(x + 8, y - 1, length // 3, CLOUD_LIGHT)


def building(art: Art, x: int, w: int, top: int, base: int, body, rng, lit=0.35, far=False) -> None:
    art.rect(x, top, w, base - top, body)
    edge = mix(body, "#000000", 0.25)
    art.vline(x + w - 1, top, base - top, edge)
    light = mix(body, "#9d7ad6", 0.35)
    art.vline(x, top, base - top, light)
    # Rooftop extras.
    roll = rng.random()
    if roll < 0.25 and w >= 6:
        art.rect(x + w // 2 - 1, top - 3, 2, 3, body)
        art.px(x + w // 2 - 1, top - 4, "#ff6fae")
    elif roll < 0.4 and w >= 8:
        art.rect(x + 1, top - 2, w - 2, 2, edge)
    elif roll < 0.5:
        art.vline(x + 2, top - 6, 6, edge)
        art.px(x + 2, top - 7, "#ff4f6d")
    # Windows: a grid, some lit.
    step_x, step_y = (3, 3) if not far else (3, 4)
    for wy in range(top + 2, base - 1, step_y):
        for wx in range(x + 2, x + w - 2, step_x):
            if rng.random() < lit:
                c = rng.choice(WINDOW)
                art.px(wx, wy, c if not far else mix(c, body, 0.45))
                if not far and rng.random() < 0.5:
                    art.px(wx + 1, wy, c)
    # A neon strip on some near towers.
    if not far and rng.random() < 0.3 and base - top > 18:
        y = top + rng.randrange(3, max(4, (base - top) // 2))
        art.hline(x + 1, y, w - 2, rng.choice(["#ff6fae", "#4fe3e8"]))


def skyline(art: Art, horizon: int, sun_x: int, rng) -> None:
    def height(x, low, high):
        near_sun = abs(x - sun_x) < 34
        return rng.randrange(low // 4 if near_sun else low, (high // 3 if near_sun else high))

    x = -4
    while x < art.w:
        w = rng.randrange(8, 17)
        h = height(x + w // 2, 34, 84)
        building(art, x, w, horizon - h, horizon, rng.choice(FAR), rng, lit=0.32, far=True)
        x += w + rng.randrange(0, 3)
    x = -6
    while x < art.w:
        w = rng.randrange(9, 20)
        h = height(x + w // 2, 18, 58)
        building(art, x, w, horizon - h, horizon, rng.choice(NEAR), rng, lit=0.5)
        x += w + rng.randrange(1, 5)
    # Shoreline: a dark promenade with a row of lamps.
    art.rect(0, horizon - 3, art.w, 3, "#1a1236")
    for lx in range(4, art.w, 11):
        art.px(lx, horizon - 4, "#ffd36e")


def water(art: Art, horizon: int, sun_x: int, rng) -> None:
    rows = art.h - horizon
    for k, c in enumerate(WATER):
        y0 = horizon + int(rows * k / len(WATER))
        art.rect(0, y0, art.w, art.h - y0, c)
    # Sun reflection: a column of warm dashes, narrowing and thinning out.
    for y in range(horizon + 1, min(art.h, horizon + 120), 2):
        depth = (y - horizon) / 120
        half = int(26 - depth * 14)
        for _ in range(3):
            if rng.random() < 0.9 - depth * 0.6:
                length = rng.randrange(3, 10)
                x = sun_x + rng.randrange(-half, half)
                art.hline(x, y, length, rng.choice(["#ffd36e", "#ffb36b", "#ff8f7a", "#ffe28a"]))
    # Neon reflections from the skyline, strongest near the shore.
    for _ in range(190):
        y = horizon + 1 + int(rng.random() ** 2.0 * (rows - 2))
        length = rng.randrange(2, 7)
        x = rng.randrange(-4, art.w)
        c = rng.choice(REFLECT)
        fade = min(1.0, (y - horizon) / rows * 1.6)
        art.hline(x, y, length, mix(c, art.get(max(0, min(art.w - 1, x)), y), 0.35 + fade * 0.55))


def boat(art: Art, x: int, y: int, flip=False) -> None:
    rows = [
        "....m....",
        "....mw...",
        "...wwww..",
        "hhhhhhhhh",
        ".hhhhhhh.",
    ]
    art.sprite(x, y, rows, {"m": "#c9bfe0", "w": CREAM, "h": "#f2ecf5"}, flip=flip)
    art.hline(x + 1, y + 5, 7, "#6c5a9e")


def birds(art: Art, horizon: int, rng) -> None:
    for _ in range(5):
        x = rng.randrange(60, art.w - 40)
        y = rng.randrange(horizon - 110, horizon - 60)
        art.px(x, y, "#2a1840")
        art.px(x + 1, y + 1, "#2a1840")
        art.px(x + 2, y, "#2a1840")


def backdrop(width=216, height=520, horizon=300, seed=7) -> Art:
    rng = seeded(seed)
    art = Art(width, height, NIGHT_TOP)
    sun_x = width // 2 + 22
    sky(art, horizon, rng)
    clouds(art, horizon, rng)
    sun(art, sun_x, horizon - 20, 50, horizon)
    birds(art, horizon, rng)
    skyline(art, horizon, sun_x, rng)
    water(art, horizon, sun_x, rng)
    boat(art, 40, horizon + 34)
    boat(art, 150, horizon + 70, flip=True)
    boat(art, 92, horizon + 132)
    return art


def palm(art: Art, base, crown, fronds, rng, facing=1) -> None:
    """A backlit palm: a ringed, curving trunk and long drooping fronds whose
    leaflets hang under the spine. Edges facing the sunset catch a pink rim."""
    shape = Art(art.w, art.h)
    lean = (base[0] + crown[0]) / 2 - facing * 14
    trunk = bezier(base, (lean, (base[1] + crown[1]) / 2 + 10), crown, 160)
    rings = []
    for k, (x, y) in enumerate(trunk):
        t = k / len(trunk)
        thick = 6 - int(t * 2.6)
        shape.rect(int(round(x - thick / 2)), int(y), thick, 2, SILHOUETTE)
        if k % 7 == 0:
            rings.append((int(round(x - thick / 2)), int(y), thick))
    cx, cy = crown
    for angle, length in fronds:
        a = math.radians(angle)
        dx, dy = math.cos(a), -math.sin(a)
        ctrl = (cx + dx * length * 0.55, cy + dy * length * 0.55 - length * 0.18)
        tip = (cx + dx * length, cy + dy * length * 0.35 + length * 0.55)
        spine = bezier((cx, cy), ctrl, tip, int(length * 2))
        for k in range(len(spine) - 1):
            x, y = spine[k]
            t = k / len(spine)
            shape.rect(int(x), int(y), 2 if t < 0.35 else 1, 2 if t < 0.2 else 1, SILHOUETTE)
            if k % 3 or t < 0.08:
                continue
            nx, ny = spine[k + 1][0] - x, spine[k + 1][1] - y
            norm = math.hypot(nx, ny) or 1
            nx, ny = nx / norm, ny / norm
            leaf = 3 + 11 * math.sin(math.pi * min(1.0, t * 1.05))
            for side in (-1, 1):
                ca, sa = math.cos(side * 1.1), math.sin(side * 1.1)
                lx, ly = nx * ca - ny * sa, nx * sa + ny * ca
                lx, ly = lx * 0.6, ly * 0.6 + 0.9
                norm = math.hypot(lx, ly) or 1
                lx, ly = lx / norm, ly / norm
                shape.line(x, y, x + lx * leaf, y + ly * leaf, SILHOUETTE)
    shape.disc(int(cx), int(cy), 4, SILHOUETTE)
    mask = shape.mask_of()
    art.apply(mask, SILHOUETTE)
    # Rim light on edges that face up and towards the sun.
    up = np.zeros_like(mask)
    up[1:, :] = mask[:-1, :]
    side = np.zeros_like(mask)
    if facing > 0:
        side[:, :-1] = mask[:, 1:]
    else:
        side[:, 1:] = mask[:, :-1]
    rim = mask & (~up | ~side)
    rim_y = np.arange(art.h)[:, None] < (crown[1] + 30)
    art.apply(rim & rim_y, RIM)
    art.apply(rim & ~rim_y, SIL_EDGE)
    for x, y, thick in rings:
        art.hline(x, y, thick, SIL_EDGE)
    for k in range(3):
        art.px(int(cx) - 2 + k * 2, int(cy) + 4, "#3a1d40")


def railing(art: Art, top: int) -> None:
    """A boardwalk rail along the bottom: a neon top rail, posts and a deck."""
    art.rect(0, top, art.w, art.h - top, "#170d2c")
    art.hline(0, top, art.w, "#ffb0bc")
    art.hline(0, top + 1, art.w, RAIL)
    art.hline(0, top + 2, art.w, RAIL_DARK)
    art.hline(0, top + 3, art.w, "#2a1640")
    for x in range(2, art.w, 15):
        art.rect(x, top + 3, 3, art.h - top - 11, "#2e1b4c")
        art.vline(x, top + 3, art.h - top - 11, "#4a2d6e")
    for y in (top + 10, top + 17):
        art.hline(0, y, art.w, "#4a2d6e")
        art.hline(0, y + 1, art.w, "#24143f")
    art.rect(0, art.h - 8, art.w, 8, "#100820")
    art.hline(0, art.h - 8, art.w, "#ff6f8a")
    art.hline(0, art.h - 7, art.w, "#3b2460")


def foreground(width=216, height=260, seed=11) -> Art:
    rng = seeded(seed)
    art = Art(width, height)
    rail_top = height - 32
    left = [(175, 56), (150, 60), (128, 50), (104, 40), (80, 46), (58, 58), (34, 64), (12, 56), (196, 44)]
    right = [(5, 56), (30, 60), (52, 50), (76, 40), (100, 46), (122, 58), (146, 64), (168, 56), (-16, 44)]
    palm(art, (24, rail_top + 6), (40, 70), left, rng, facing=1)
    palm(art, (width - 20, rail_top + 6), (width - 40, 92), right, rng, facing=-1)
    railing(art, rail_top)
    return art


# --------------------------------------------------------------- app icons
TILE = 30
ICON = 32


def tile(colour: str, light: str, dark: str, outline="#2a1840") -> Art:
    """A rounded pixel tile with a lit top edge, a darker base and a drop
    shadow, 32 x 32 with the shadow."""
    art = Art(ICON, ICON)
    shape = Art(ICON, ICON)
    steps = [3, 2, 1]
    for y in range(TILE):
        inset = steps[y] if y < 3 else (steps[TILE - 1 - y] if y >= TILE - 3 else 0)
        shape.hline(1 + inset, 1 + y, TILE - 2 * inset, colour)
    mask = shape.mask_of()
    # Shadow first, offset down by two.
    shadow = np.zeros_like(mask)
    shadow[2:, :] = mask[:-2, :]
    art.apply(shadow & ~mask, (14, 8, 30, 150))
    art.apply(mask, colour)
    # Base: the bottom three rows darker, for thickness.
    rows = np.where(mask.any(axis=1))[0]
    bottom = rows.max()
    base = mask.copy()
    base[: bottom - 2, :] = False
    art.apply(base, dark)
    # Highlight along the top and left inside edge.
    top = rows.min()
    hi = np.zeros_like(mask)
    hi[top + 1, :] = mask[top + 1, :] & mask[top, :]
    art.apply(hi, light)
    col = np.where(mask.any(axis=0))[0].min()
    left = np.zeros_like(mask)
    left[top + 2: bottom - 3, col + 1] = True
    art.apply(left & mask, light)
    art.outline(mask, outline)
    return art


def glyph_mask(rows, x0, y0):
    mask = np.zeros((ICON, ICON), bool)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != ".":
                mask[y0 + j, x0 + i] = True
    return mask


def icon_maps() -> Art:
    art = tile("#4fd1b5", "#9df0dc", "#2b9f8a")
    # A folded map: three panels in a zigzag, crossed by a river and a road.
    folded = Art(ICON, ICON)
    folded.poly([(5, 12), (12, 10), (19, 12), (26, 10), (26, 25), (19, 27), (12, 25), (5, 27)], "#fff4d6")
    fm = folded.mask_of()
    art.apply(fm, "#fff4d6")
    middle = fm.copy()
    middle[:, :12] = False
    middle[:, 19:] = False
    art.apply(middle, "#ffe2b0")
    river = Art(ICON, ICON)
    river.line(5, 22, 26, 15, "#ffffff", width=3)
    art.apply(river.mask_of() & fm, "#5ec8e8")
    road = Art(ICON, ICON)
    road.line(8, 12, 22, 27, "#ffffff", width=2)
    art.apply(road.mask_of() & fm, "#ffb36b")
    park = Art(ICON, ICON)
    park.rect(20, 19, 5, 4, "#ffffff")
    art.apply(park.mask_of() & fm, "#8fe0a0")
    art.outline(fm, "#1f5a55")
    pin = ["..ppppp..", ".ppppppp.", "pppwwwppp", "ppwwwwwpp", "pppwwwppp", ".ppppppp.", "..ppppp..", "...ppp...", "....p...."]
    pm = glyph_mask(pin, 13, 2)
    art.sprite(13, 2, pin, {"p": "#ff5a7a", "w": CREAM})
    art.px(15, 3, "#ffa3b8")
    art.px(14, 4, "#ffa3b8")
    art.outline(pm, "#6a1a3a")
    sparkle_px(art, 5, 5)
    return art


def sparkle_px(art: Art, x: int, y: int) -> None:
    art.px(x, y, CREAM)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        art.px(x + dx, y + dy, "#fff9d8")


def icon_messages() -> Art:
    art = tile("#f27aa0", "#ffb0c8", "#c4507a")
    bubble = [
        "..wwwwwwwwwwwwwwwwww..",
        ".wwwwwwwwwwwwwwwwwwww.",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        "wwwwwwwwwwwwwwwwwwwwww",
        ".wwwwwwwwwwwwwwwwwwww.",
        "..wwwwwwwwwwwwwwwwww..",
        "..wwww................",
        "..www.................",
        "..ww..................",
    ]
    mask = glyph_mask(bubble, 5, 6)
    art.apply(mask, CREAM)
    shade = mask.copy()
    shade[: 6 + 9, :] = False
    art.apply(shade, "#f3dccf")
    art.outline(mask, "#4a1838")
    for k in range(3):
        art.rect(10 + k * 5, 12, 3, 3, "#3a1a33")
    return art


def icon_estate() -> Art:
    art = tile("#f6b25a", "#ffd994", "#c4823a")
    walls = Art(ICON, ICON)
    walls.rect(8, 14, 16, 12, "#fff1d6")
    wm = walls.mask_of()
    art.apply(wm, "#fff1d6")
    low = wm.copy()
    low[:23, :] = False
    art.apply(low, "#f0d4b0")
    art.rect(13, 17, 6, 9, "#5a2a2e")
    art.rect(14, 18, 4, 8, "#3fd0c0")
    art.vline(16, 18, 8, "#2a9a90")
    art.px(17, 22, "#ffd36e")
    art.outline(wm, "#6a2238")
    roof = Art(ICON, ICON)
    roof.poly([(16, 3), (28, 15), (24, 15), (16, 7), (8, 15), (4, 15)], "#ff6f7f")
    roof.rect(22, 5, 3, 5, "#ff6f7f")
    rm = roof.mask_of()
    art.apply(rm, "#ff6f7f")
    top = rm.copy()
    top[8:, :] = False
    art.apply(top & rm, "#ff9aa4")
    art.outline(rm, "#6a2238")
    sparkle_px(art, 6, 5)
    return art


def icon_stash() -> Art:
    art = tile("#a99be8", "#d4ccff", "#7867c0")
    chest = Art(ICON, ICON)
    chest.rect(5, 9, 22, 17, "#3a2a5c")
    chest.rect(6, 8, 20, 1, "#3a2a5c")
    cm = chest.mask_of()
    art.apply(cm, "#3a2a5c")
    art.rect(6, 9, 20, 6, "#4a3878")
    art.rect(8, 10, 6, 4, "#5fe8d8")
    art.rect(18, 10, 6, 4, "#5fe8d8")
    art.hline(8, 10, 6, "#c8fff6")
    art.hline(18, 10, 6, "#c8fff6")
    art.hline(5, 15, 22, "#22163c")
    art.rect(6, 16, 20, 9, "#4a3878")
    art.rect(6, 23, 20, 2, "#3a2a5c")
    art.rect(14, 14, 4, 6, "#ffcf5a")
    art.rect(15, 16, 2, 2, "#3a2a5c")
    art.px(14, 14, "#fff0b0")
    art.outline(cm, "#1e1338")
    sparkle_px(art, 26, 5)
    return art


def icon_calendar() -> Art:
    art = Art(ICON, ICON)
    page = Art(ICON, ICON)
    steps = [3, 2, 1]
    for y in range(TILE):
        inset = steps[y] if y < 3 else (steps[TILE - 1 - y] if y >= TILE - 3 else 0)
        page.hline(1 + inset, 1 + y, TILE - 2 * inset, "#fff3d9")
    mask = page.mask_of()
    shadow = np.zeros_like(mask)
    shadow[2:, :] = mask[:-2, :]
    art.apply(shadow & ~mask, (14, 8, 30, 150))
    art.apply(mask, "#fff3d9")
    band = mask.copy()
    band[10:, :] = False
    art.apply(band, "#ff6f7f")
    hi = mask.copy()
    hi[:2, :] = False
    hi[3:, :] = False
    art.apply(hi, "#ffa0a8")
    line = mask.copy()
    line[:10, :] = False
    line[11:, :] = False
    art.apply(line, "#c9475a")
    base = mask.copy()
    rows = np.where(mask.any(axis=1))[0]
    base[: rows.max() - 2, :] = False
    art.apply(base, "#e9d8b8")
    art.outline(mask, "#2a1840")
    for x in (9, 21):
        art.rect(x, 0, 2, 5, "#5a4a6e")
        art.px(x, 0, "#8a7aa0")
    # The day number is drawn by the game, so the page stays blank here.
    return art


def icon_settings() -> Art:
    art = tile("#b8b4d8", "#e2deff", "#8a86b0")
    gear = Art(ICON, ICON)
    gear.disc(16, 15, 9, "#ecE9f8".lower())
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        x = 16 + math.cos(a) * 10
        y = 15 + math.sin(a) * 10
        gear.rect(int(round(x)) - 2, int(round(y)) - 2, 4, 4, "#ece9f8")
    gm = gear.mask_of()
    art.apply(gm, "#e4e0f4")
    lower = gm.copy()
    lower[:17, :] = False
    art.apply(lower, "#bdb8d8")
    art.outline(gm, "#3a3060")
    art.disc(16, 15, 5, "#3a3060")
    art.disc(16, 15, 4, "#2f6f78")
    art.disc(16, 15, 3, "#4fe3d0")
    art.px(15, 14, "#d8fff8")
    art.px(14, 15, "#a8fff0")
    return art


ICONS = {
    "app_maps": icon_maps, "app_messages": icon_messages, "app_estate": icon_estate,
    "app_stash": icon_stash, "app_calendar": icon_calendar, "app_settings": icon_settings,
}


# ---------------------------------------------------------- property scenes
PICTURE_W = 200
PICTURE_H = 50


def scene_backdrop(rng, sun_x=140) -> Art:
    art = Art(PICTURE_W, PICTURE_H, "#2a1a52")
    horizon = PICTURE_H - 8
    bands = ["#3a2266", "#5a2a78", "#8a3384", "#bd4384", "#e3587c", "#f97d70", "#ff9d6a", "#ffb46a"]
    hs = [4, 4, 4, 5, 5, 5, 5, 6]
    art.bands(0, bands, hs)
    art.rect(0, sum(hs), PICTURE_W, horizon - sum(hs), "#ffc471")
    r = 24
    for dy in range(-r, r + 1):
        y = horizon - 6 + dy
        if y >= horizon or y < 0:
            continue
        t = (dy + r) / (2 * r)
        c = SUN[min(len(SUN) - 1, int(t * len(SUN)))]
        half = int(math.floor(math.sqrt(max(0.0, r * r - dy * dy)) + 0.4))
        art.hline(sun_x - half, y, half * 2 + 1, c)
    for y, gap in ((horizon - 12, 1), (horizon - 8, 1), (horizon - 5, 2), (horizon - 2, 2)):
        for k in range(gap):
            art.hline(sun_x - 26, y + k, 53, "#ff9d6a" if y < horizon - 6 else "#ffb46a")
    for y in (6, 11, 17):
        x = rng.randrange(0, PICTURE_W - 40)
        art.hline(x, y, rng.randrange(14, 34), "#ff9fb4")
    x = -2
    while x < PICTURE_W:
        w = rng.randrange(7, 14)
        h = rng.randrange(14, 34) if abs(x - sun_x) > 30 else rng.randrange(6, 14)
        building(art, x, w, horizon - h, horizon, rng.choice(["#4a2f80", "#3d2872", "#56388a"]), rng, lit=0.4)
        x += w + rng.randrange(0, 3)
    art.rect(0, horizon, PICTURE_W, PICTURE_H - horizon, "#1a1233")
    for dx in range(0, PICTURE_W, 12):
        art.hline(dx + 2, horizon + 4, 5, "#4a3a7a")
    art.hline(0, horizon, PICTURE_W, "#2e2152")
    return art


def scene_palms(art: Art, rng) -> None:
    def frond_set(cx, cy, flip):
        for angle, length, droop in ((150, 26, 10), (120, 22, 4), (60, 22, 4), (30, 28, 10), (5, 22, 16), (175, 20, 16)):
            a = math.radians(180 - angle if flip else angle)
            tip = (cx + math.cos(a) * length, cy - math.sin(a) * length * 0.5 + droop)
            ctrl = (cx + math.cos(a) * length * 0.5, cy - 7)
            for k, (x, y) in enumerate(bezier((cx, cy), ctrl, tip, length * 2)):
                art.px(int(x), int(y), SILHOUETTE)
                if k % 2 == 0 and k < length * 1.8:
                    for j in range(int(4 * (1 - k / (length * 2))) + 1):
                        art.px(int(x), int(y) + 1 + j, SILHOUETTE)
        art.disc(cx, cy, 2, SILHOUETTE)

    for base_x, top_y, flip in ((30, 6, False), (PICTURE_W - 32, 3, True)):
        for k, (x, y) in enumerate(bezier((base_x, PICTURE_H - 8), (base_x + (8 if not flip else -8), 26), (base_x + (3 if not flip else -3), top_y), 40)):
            art.rect(int(x), int(y), 2, 2, SILHOUETTE)
        frond_set(base_x + (3 if not flip else -3), top_y, flip)


def lamp(art: Art, x: int, top: int, bottom: int) -> None:
    art.vline(x, top, bottom - top, "#1e1238")
    art.hline(x - 2, top, 5, "#1e1238")
    art.px(x - 2, top + 1, "#ffd36e")
    art.px(x + 2, top + 1, "#ffd36e")


def paint_flat(art: Art) -> None:
    """Stash Flat: a three-storey deco block with lit windows and a teal door."""
    x, w, top, base = 52, 66, 13, PICTURE_H - 8
    art.rect(x + w - 10, top + 2, 10, base - top - 2, "#b85a7a")
    art.rect(x, top, w - 10, base - top, "#5e4580")
    art.rect(x - 2, top - 3, w - 6, 3, "#ff7f8a")
    art.rect(x + 14, top - 7, 12, 4, "#3a2a5e")
    art.rect(x + 18, top - 9, 4, 2, "#2a1d44")
    for floor in range(3):
        y = top + 4 + floor * 8
        art.hline(x, y + 6, w - 10, "#ff7f8a" if floor < 2 else "#5e4580")
        for k in range(6):
            wx = x + 4 + k * 8
            lit = (k + floor) % 4 != 1
            art.rect(wx, y, 4, 4, "#ffd36e" if lit else "#3a2a5e")
            if lit:
                art.px(wx, y, "#fff2b0")
    art.rect(x + 8, base - 9, 14, 2, "#ff7fa0")
    art.rect(x + 10, base - 7, 10, 7, "#2a1d44")
    art.rect(x + 11, base - 6, 4, 6, "#3fe0c8")
    art.rect(x + 16, base - 6, 3, 6, "#3fe0c8")
    art.hline(x - 4, base - 1, w + 8, "#140c26")
    lamp(art, x + w + 22, base - 17, base)


def paint_house(art: Art) -> None:
    """Safe House: a low house with a tiled roof, a porch light and palms."""
    x, w, base = 50, 70, PICTURE_H - 8
    art.poly([(x - 4, base - 18), (x + w // 2, base - 30), (x + w + 4, base - 18)], "#c4504a")
    for k in range(5):
        art.hline(x - 2 + k * 2, base - 18 - k * 2, w + 4 - k * 4, "#e0675a" if k % 2 else "#c4504a")
    art.rect(x, base - 18, w, 18, "#f2d9b8")
    art.hline(x, base - 18, w, "#d8b896")
    for wx in (x + 6, x + w - 18):
        art.rect(wx, base - 14, 12, 7, "#5a3a5e")
        art.rect(wx + 1, base - 13, 10, 5, "#ffd36e")
        art.vline(wx + 6, base - 13, 5, "#c48a4a")
    art.rect(x + w // 2 - 5, base - 13, 10, 13, "#6a3a3e")
    art.rect(x + w // 2 - 4, base - 12, 8, 12, "#3fb8a8")
    art.px(x + w // 2 + 2, base - 6, "#ffd36e")
    art.px(x + w // 2 - 7, base - 13, "#ffe9a0")
    art.rect(x - 8, base - 3, w + 16, 3, "#2e6a4a")
    art.hline(x - 8, base - 3, w + 16, "#3f8a5a")


def paint_lockup(art: Art) -> None:
    """Lock-up: a squat garage with a roll-up door and a teal neon trim."""
    x, w, base = 48, 64, PICTURE_H - 8
    art.rect(x, base - 24, w, 24, "#4b3a75")
    art.rect(x - 3, base - 27, w + 6, 3, "#3a2a5e")
    art.hline(x - 3, base - 27, w + 6, "#42e8d0")
    art.hline(x - 3, base - 25, w + 6, "#2aa898")
    art.rect(x + 14, base - 33, 26, 6, "#2a1d44")
    art.rect(x + 15, base - 32, 24, 4, "#ff6fae")
    art.rect(x + 8, base - 19, w - 16, 19, "#2a2040")
    for y in range(base - 18, base, 2):
        art.hline(x + 9, y, w - 18, "#8a83a8")
        art.hline(x + 9, y + 1, w - 18, "#6e6890")
    art.hline(x + 9, base - 19, w - 18, "#42e8d0")
    art.rect(x + w // 2 - 3, base - 4, 6, 2, "#ffd36e")
    lamp(art, x + w + 18, base - 16, base)


def paint_body_shop(art: Art) -> None:
    """Body Shop: two bays, one open with a car inside, under a big sign."""
    x, w, base = 40, 92, PICTURE_H - 8
    art.rect(x, base - 26, w, 26, "#3e3070")
    art.rect(x, base - 30, w, 4, "#2a1d50")
    art.rect(x + 20, base - 37, 52, 7, "#2a1d44")
    art.rect(x + 21, base - 36, 50, 5, "#ffd36e")
    for k in range(9):
        art.rect(x + 24 + k * 5, base - 35, 3, 3, "#c4823a")
    for k, bay in enumerate((x + 6, x + 50)):
        art.rect(bay, base - 20, 36, 20, "#211838")
        if k == 0:
            for y in range(base - 19, base, 2):
                art.hline(bay + 1, y, 34, "#7d76a0")
        else:
            art.rect(bay + 1, base - 19, 34, 19, "#4a3a78")
            art.rect(bay + 6, base - 9, 24, 6, "#ff5a7a")
            art.rect(bay + 10, base - 13, 14, 4, "#ff5a7a")
            art.rect(bay + 12, base - 12, 10, 2, "#9fe8ff")
            art.rect(bay + 8, base - 3, 4, 3, "#140c26")
            art.rect(bay + 24, base - 3, 4, 3, "#140c26")
            art.px(bay + 29, base - 7, "#ffe9a0")
    art.hline(x, base - 21, w, "#42e8d0")


def paint_warehouse(art: Art) -> None:
    """Dodge Island Warehouse: a long shed with a saw-tooth roof, containers
    and a crane against the sky."""
    base = PICTURE_H - 8
    art.rect(150, 4, 3, base - 4, "#2a1d44")
    art.rect(120, 4, 44, 3, "#2a1d44")
    art.vline(132, 7, 10, "#2a1d44")
    art.rect(128, 17, 8, 4, "#ff6f8a")
    x, w = 24, 104
    for k in range(6):
        sx = x + k * 18
        art.poly([(sx, base - 22), (sx + 18, base - 30), (sx + 18, base - 22)], "#5a4a8a")
        art.vline(sx + 17, base - 30, 8, "#ffd36e")
    art.rect(x, base - 22, w + 4, 22, "#463a78")
    art.hline(x, base - 22, w + 4, "#5e52a0")
    for k in range(4):
        dx = x + 8 + k * 25
        art.rect(dx, base - 15, 16, 15, "#2a2046")
        for y in range(base - 14, base, 2):
            art.hline(dx + 1, y, 14, "#6e6890")
    for k, c in enumerate(("#ff6f8a", "#3fc8d8", "#ffb36b", "#8a6fd8")):
        cx = 138 + (k % 2) * 16
        cy = base - 8 - (k // 2) * 7
        art.rect(cx, cy, 15, 6, c)
        for vx in range(cx + 2, cx + 14, 3):
            art.vline(vx, cy + 1, 4, mix(c, "#000000", 0.25))


PROPERTIES = {
    "property_stash_flat": (paint_flat, 3),
    "property_safe_house": (paint_house, 5),
    "property_lockup": (paint_lockup, 8),
    "property_body_shop": (paint_body_shop, 13),
    "property_warehouse": (paint_warehouse, 21),
}


def property_picture(painter, seed) -> Art:
    rng = seeded(seed)
    art = scene_backdrop(rng)
    scene_palms(art, rng)
    painter(art)
    return art


# --------------------------------------------------------------------- main
def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    back = backdrop()
    back.save(OUT / "wallpaper_back.png")
    front = foreground()
    front.save(OUT / "wallpaper_front.png")
    for name, fn in ICONS.items():
        fn().save(OUT / f"{name}.png")
    for name, (painter, seed) in PROPERTIES.items():
        property_picture(painter, seed).save(OUT / f"{name}.png")
    print("Wrote wallpaper, %d icons and %d property pictures to %s" % (len(ICONS), len(PROPERTIES), OUT.relative_to(ROOT)))
    if "--preview" in sys.argv:
        preview(back, front)


def preview(back: Art, front: Art) -> None:
    """A 360 x 800 home-screen-sized view at 2x, plus icons and pictures."""
    view_w, view_h = 180, 400
    horizon_on_screen = 320
    canvas = Art(view_w, view_h, NIGHT_TOP)
    canvas.paste(back, (view_w - back.w) // 2, horizon_on_screen - 300)
    canvas.paste(front, (view_w - front.w) // 2, view_h - front.h)
    for k, name in enumerate(ICONS):
        ic = Art(ICON, ICON)
        ic.a = np.array(Image.open(OUT / f"{name}.png").convert("RGBA"))
        canvas.paste(ic, 16 + (k % 3) * 56, 232 + (k // 3) * 44)
        if name == "app_calendar":
            font = ImageFont.truetype(str(PIXEL_FONT), 16)
            digits = Image.new("L", (ICON, ICON), 0)
            d = ImageDraw.Draw(digits)
            d.fontmode = "1"
            w = d.textlength("11", font=font)
            d.text(((ICON - w) / 2 + 1, 10), "11", font=font, fill=255)
            day = Art(ICON, ICON)
            day.apply(np.array(digits) > 0, "#241a33")
            canvas.paste(day, 16 + (k % 3) * 56, 232 + (k // 3) * 44)
    big = Image.fromarray(canvas.a, "RGBA").resize((view_w * 2, view_h * 2), Image.NEAREST)
    pics = [Image.open(OUT / f"{n}.png") for n in PROPERTIES]
    sheet = Image.new("RGBA", (view_w * 2 + 20 + PICTURE_W * 2, max(view_h * 2, len(pics) * (PICTURE_H * 2 + 8))), (40, 40, 40, 255))
    sheet.paste(big, (0, 0))
    for k, p in enumerate(pics):
        sheet.paste(p.resize((PICTURE_W * 2, PICTURE_H * 2), Image.NEAREST), (view_w * 2 + 20, k * (PICTURE_H * 2 + 8)))
    path = ROOT / "build" / "scenes-preview.png"
    path.parent.mkdir(exist_ok=True)
    sheet.save(path)
    print("Preview:", path.relative_to(ROOT))


if __name__ == "__main__":
    main()
