"""Builds the hand-tiled pixel map of Miami.

The pieces are drawn by hand in this file: water with shallows and ripples,
shore and surf, sand, grass, streets with lane marks, bridges with rails and
lamps, and a building set for each kind of neighbourhood (towers, art deco,
houses with tiled roofs, warehouses with murals, mansions, the port). They
are laid out on the real geography from build/city.json, one pixel to one
map unit, on axis-aligned street grids so every edge stays a clean pixel.

    godot --headless --script res://tools/export_city.gd
    python3 tools/pixel_map.py

Writes assets/map/miami.png (the map at 1x), miami_overview.png (drawn for
1/2x) and miami_ripples.png (which water pixels shimmer, and when).
"""
import json
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

CITY = Path("build/city.json")
OUT = Path("assets/map")


def rgb(hex_code):
    hex_code = hex_code.lstrip("#")
    return tuple(int(hex_code[i:i + 2], 16) for i in (0, 2, 4))


C = {k: rgb(v) for k, v in {
    "deep": "#0c2a44", "bay": "#0f3a58", "mid": "#14506f", "shallow": "#1c6d88", "lagoon": "#2a8f9f",
    "light": "#47b3b4", "foam": "#dff7f0",
    "street": "#2b2140", "curb": "#4a3d60", "walk": "#5e4f74", "road": "#231a36", "lane": "#e6dcea",
    "lane_gold": "#ffc86e", "tarmac": "#363048", "runway": "#77708c", "concrete": "#4e4560",
    "grass": "#2f6b4a", "grass_lt": "#3f8357", "grass_dk": "#245a3e", "fairway": "#4e9a5c",
    "tree_dk": "#1b4232", "tree": "#347850", "tree_lt": "#56a062", "palm": "#4f9a5c", "palm_dk": "#2c6440",
    "trunk": "#7a5640", "sand": "#e8c890", "sand_dk": "#d2ac76", "sand_lt": "#f4deb0",
    "wood": "#8b5e3e", "wood_dk": "#62402c", "white": "#f4efe8", "ink": "#160f2a", "gold": "#ffd59d",
    "sun": "#ffd38c", "win_dk": "#232a48", "neon_pink": "#ff4fd1", "neon_cyan": "#42e8ff",
    "pool": "#7fe0e8", "rail": "#c9bcd6", "deck": "#3a2f52", "red": "#e0455a", "steel": "#8a8098",
}.items()}

STYLES = {
    "downtown": "tower", "brickell": "tower", "edgewater": "tower_low", "mid_beach": "deco_tall",
    "south_beach": "deco", "north_beach": "deco", "north_bay_village": "midrise", "overtown": "midrise",
    "design_district": "warehouse", "wynwood": "warehouse", "allapattah": "house", "little_havana": "house",
    "little_haiti": "house", "upper_east_side": "village", "coral_gables": "village", "coconut_grove": "village",
    "key_biscayne": "village", "virginia_key": "sparse", "watson_island": "midrise_low", "dodge_island": "port",
    "venetian_islands": "mansion", "palm_hibiscus": "mansion", "star_island": "mansion", "sunset_islands": "mansion",
    "fisher_island": "mansion", "airport": None,
}
# Block width, depth, facade height range, lots per block, chance a lot stays empty.
GRID = {
    "tower": (16, 16, (10, 26), (1, 2), 0.04), "tower_low": (16, 16, (7, 16), (1, 2), 0.06),
    "deco": (20, 13, (5, 8), (1, 2), 0.05), "deco_tall": (22, 15, (8, 14), (1, 1), 0.05),
    "house": (20, 13, (3, 4), (2, 3), 0.1), "village": (22, 15, (3, 4), (2, 2), 0.2),
    "warehouse": (22, 16, (4, 6), (1, 2), 0.06), "midrise": (16, 16, (5, 9), (2, 2), 0.08),
    "midrise_low": (16, 16, (3, 6), (1, 2), 0.35), "mansion": (13, 9, (3, 4), (1, 1), 0.15),
    "sparse": (24, 18, (3, 4), (1, 1), 0.6), "port": (24, 14, (4, 6), (1, 1), 0.3),
}
WALLS = {
    "tower": ["#3f5c96", "#34789f", "#58488c", "#2a4670", "#6e5aa8", "#4a6aa0", "#8a9ab8", "#5e8fa8"],
    "deco": ["#f0b8c8", "#a9e3e0", "#ffe6be", "#c8b4f0", "#b4ecc8", "#ffc8a0"],
    "house": ["#e6d6be", "#f0c8aa", "#d2e6dc", "#fae6c8", "#e8c4d4", "#bfe3f0", "#f6d08a"],
    "warehouse": ["#6e6078", "#826e6e", "#606878", "#7a6a5a"],
    "midrise": ["#96706a", "#786482", "#aa8c78", "#8a7a92"],
    "mansion": ["#f4efe8", "#fae6c8", "#f0d8e0"],
}
ROOF_TILES = ["#c75f4c", "#b0503f", "#dc785a"]
MURALS = ["#ff4fd1", "#42e8ff", "#ffd59d", "#85e6cd", "#fb7da3", "#b59cf2", "#ff9f6b"]
BOULEVARDS = {"Biscayne Blvd", "Ocean Dr", "Brickell Ave", "Collins Ave", "Lincoln Rd", "S Bayshore Dr"}


def shade(color, amount):
    """Lighter for amount > 0, darker for amount < 0."""
    c = np.array(color, float)
    c = c + (255 - c) * amount if amount > 0 else c * (1 + amount)
    return tuple(int(v) for v in np.clip(c, 0, 255))


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = np.zeros((h, w, 3), np.uint8)

    def rect(self, x, y, w, h, color):
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w), min(y + h, self.h)
        if x1 > x0 and y1 > y0:
            self.img[y0:y1, x0:x1] = color

    def px(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img[y, x] = color

    def darken(self, x, y, w, h, factor):
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w), min(y + h, self.h)
        if x1 > x0 and y1 > y0:
            self.img[y0:y1, x0:x1] = (self.img[y0:y1, x0:x1] * factor).astype(np.uint8)

    def sprite(self, x, y, rows, colors):
        for dy, line in enumerate(rows):
            for dx, ch in enumerate(line):
                if ch in colors:
                    self.px(x + dx, y + dy, colors[ch])


def mask_of(polys, w, h, width=None):
    image = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(image)
    for poly in polys:
        pts = [tuple(p) for p in poly]
        if len(pts) < 2:
            continue
        if width is None:
            if len(pts) >= 3:
                draw.polygon(pts, fill=1)
        else:
            draw.line(pts, fill=1, width=int(width), joint="curve")
    return np.array(image, bool)


def grow(mask, steps):
    out = mask.copy()
    for _ in range(steps):
        g = out.copy()
        g[1:] |= out[:-1]
        g[:-1] |= out[1:]
        g[:, 1:] |= out[:, :-1]
        g[:, :-1] |= out[:, 1:]
        out = g
    return out


def distance_from(mask, limit):
    dist = np.full(mask.shape, limit + 1, np.int16)
    dist[mask] = 0
    current = mask.copy()
    for step in range(1, limit + 1):
        nxt = grow(current, 1)
        dist[nxt & ~current] = step
        current = nxt
    return dist


def noise(w, h, seed):
    ys, xs = np.mgrid[0:h, 0:w]
    v = (xs * 73856093) ^ (ys * 19349663) ^ (seed * 83492791)
    v = (v ^ (v >> 13)) * 1274126177
    return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0


def walk(path):
    """Every pixel along a polyline, in order."""
    out = []
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(n):
            out.append((round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)))
    return out


def main():
    city = json.loads(CITY.read_text())
    W, H = int(city["size"][0]), int(city["size"][1])
    rng = random.Random(7)
    cv = Canvas(W, H)
    hashv = noise(W, H, 1)

    land = mask_of(city["land"], W, H)
    for way in city["waterways"]:
        land &= ~mask_of([way["path"]], W, H, width=way["width"])
    ocean = mask_of([city["ocean"]], W, H) & ~land
    water = ~land
    dist = distance_from(land, 10)
    district = np.full((H, W), -1, np.int16)
    for k, d in enumerate(city["districts"]):
        district[mask_of([d["outline"]], W, H) & land] = k

    # Water: deep ocean, the bay, turquoise shallows dithered into each other.
    checker = (np.add.outer(np.arange(H), np.arange(W)) & 1).astype(bool)
    cv.img[water] = C["bay"]
    cv.img[ocean] = C["deep"]
    bands = [(1, 2, "lagoon"), (3, 5, "shallow"), (6, 9, "mid")]
    for lo, hi, key in bands:
        band = water & (dist >= lo) & (dist <= hi)
        cv.img[band] = C[key]
    for edge, key in [(3, "lagoon"), (6, "shallow"), (10, "mid")]:
        cv.img[water & (dist == edge) & checker] = C[key]
    ripples = np.zeros((H, W), np.uint8)
    ys, xs = np.mgrid[0:H, 0:W]
    dash = water & (dist >= 3) & (ys % 5 == 0) & (((xs + (ys * 7) % 13) % 14) < 3) & (noise(W, H, 5)[:, :] < 0.55)
    phase = 1 + (noise(W // 14 + 1, H, 9)[ys, xs // 14] * 3).astype(np.uint8).clip(0, 2)
    ripples[dash] = phase[dash]
    cv.img[dash] = (cv.img[dash].astype(int) + 22).clip(0, 255).astype(np.uint8)

    # Ground: streets everywhere on land, then the special grounds.
    cv.img[land] = C["street"]
    near_water = land & grow(water, 2)
    cv.img[near_water] = C["walk"]
    beach = mask_of(city["beaches"], W, H) & land
    parks = mask_of(city["parks"], W, H) & land
    airfield = mask_of([city["airfield"]], W, H) & land if city["airfield"] else np.zeros_like(land)
    yards = np.zeros_like(land)
    for x, y, w, h in city["yards"]:
        yards[int(y):int(y + h), int(x):int(x + w)] = True
    yards &= land
    cv.img[airfield] = C["tarmac"]
    cv.img[yards] = C["concrete"]
    cv.img[parks] = C["grass"]
    n2 = noise(W, H, 2)
    cv.img[parks & (n2 < 0.09)] = C["grass_lt"]
    cv.img[parks & (n2 > 0.93)] = C["grass_dk"]
    cv.img[beach] = C["sand"]
    cv.img[beach & (n2 < 0.07)] = C["sand_dk"]
    cv.img[beach & (n2 > 0.95)] = C["sand_lt"]
    surf = water & grow(beach, 1)
    cv.img[surf] = C["foam"]
    second = water & (dist == 3) & grow(beach, 3) & (noise(W, H, 3) < 0.55)
    cv.img[second] = C["foam"]
    ripples[surf | second] = 1 + (noise(W, H, 4)[surf | second] * 3).astype(np.uint8).clip(0, 2)

    # Roads: the band blocks keep clear of, then the surface and its markings.
    road_band = np.zeros_like(land)
    for road in city["roads"]:
        width = 9 if road["kind"] == "highway" else 6
        road_band |= mask_of([road["path"]], W, H, width=width + 2)
    for runway in city["runways"]:
        road_band |= mask_of([runway], W, H, width=9)
    barrier = road_band | parks | beach | airfield | yards | water | grow(water, 1)

    for runway in city["runways"]:
        m = mask_of([runway], W, H, width=7) & land
        cv.img[m] = C["runway"]
        for i, (x, y) in enumerate(walk(runway)):
            if i % 8 < 4:
                cv.px(x, y, C["white"])
    for road in city["roads"]:
        highway = road["kind"] == "highway"
        width = 9 if highway else 6
        body = mask_of([road["path"]], W, H, width=width) & land
        edge = body & ~(mask_of([road["path"]], W, H, width=width - 2))
        cv.img[body] = C["road"]
        cv.img[edge] = C["curb"]
        for i, (x, y) in enumerate(walk(road["path"])):
            if land[min(y, H - 1), min(x, W - 1)] and i % 6 < 3:
                cv.px(x, y, C["lane_gold"] if highway else C["lane"])

    # Blocks and buildings, district by district, on axis-aligned grids.
    free = land & ~barrier
    table = np.pad(free.astype(np.int32), ((1, 0), (1, 0))).cumsum(0).cumsum(1)

    def all_free(x, y, w, h):
        if x < 0 or y < 0 or x + w > W or y + h > H:
            return False
        return table[y + h, x + w] - table[y, x + w] - table[y + h, x] + table[y, x] == w * h

    buildings = []
    pavements = []
    yards_to_green = []
    green_styles = ("house", "village", "mansion", "sparse")
    for k, d in enumerate(city["districts"]):
        style = STYLES.get(d["id"])
        if style is None:
            continue
        bw, bd, heights, lots, empty = GRID[style]
        ys_d, xs_d = np.nonzero(district == k)
        if len(xs_d) == 0:
            continue
        x_min, x_max, y_min, y_max = xs_d.min(), xs_d.max(), ys_d.min(), ys_d.max()
        local = random.Random(k * 101 + 3)
        if style == "mansion":
            # Island estates: lawn to the water's edge, houses packed where they fit.
            lawn = (district == k) & ~road_band
            cv.img[lawn] = C["grass"]
            cv.img[lawn & (n2 < 0.08)] = C["grass_lt"]
            taken = np.zeros_like(lawn)
            for y in range(y_min, y_max - bd + 1, 2):
                for x in range(x_min, x_max - bw + 1, 2):
                    if all_free(x, y, bw, bd) and not taken[max(y - 2, 0):y + bd + 2, max(x - 2, 0):x + bw + 2].any():
                        taken[y:y + bd, x:x + bw] = True
                        planned = plan_block((x, y, bw, bd), style, heights, lots, 0.0, local)
                        buildings.extend(planned[1:])
            continue
        if style in green_styles:
            lawn = (district == k) & ~barrier & ~near_water
            cv.img[lawn] = C["grass"]
            cv.img[lawn & (n2 < 0.06)] = C["grass_lt"]
            street_lines = np.zeros_like(lawn)
            for gx in range(x_min - (x_min % (bw + 3)), x_max + bw, bw + 3):
                street_lines[:, max(gx - 3, 0):max(gx, 0)] = True
            for gy in range(y_min - (y_min % (bd + 3)), y_max + bd, bd + 3):
                street_lines[max(gy - 3, 0):max(gy, 0), :] = True
            cv.img[lawn & street_lines] = C["street"]
        for row, y in enumerate(range(y_min - (y_min % (bd + 3)), y_max, bd + 3)):
            for col, x in enumerate(range(x_min - (x_min % (bw + 3)), x_max, bw + 3)):
                gx = x + (2 if col % 4 == 3 else 0)
                gy = y + (2 if row % 4 == 3 else 0)
                w, h = bw - (2 if col % 4 == 3 else 0), bd - (2 if row % 4 == 3 else 0)
                block = None
                if all_free(gx, gy, w, h) and district[gy, gx] == k:
                    block = (gx, gy, w, h)
                else:
                    for sx, sy, sw, sh in [(gx, gy, w // 2, h), (gx + w // 2, gy, w - w // 2, h),
                                           (gx, gy, w, h // 2), (gx, gy + h // 2, w, h - h // 2)]:
                        if sw >= 8 and sh >= 7 and all_free(sx, sy, sw, sh) and district[sy, sx] == k:
                            block = (sx, sy, sw, sh)
                            break
                if block is None:
                    continue
                if local.random() < empty * 0.5:
                    yards_to_green.append(block)
                    continue
                planned = plan_block(block, style, heights, lots, empty, local)
                pavements.append(planned[0])
                buildings.extend(planned[1:])

    for bx, by, bw, bh in yards_to_green:
        cv.rect(bx, by, bw, bh, C["grass"])
        for _ in range(max(1, bw * bh // 40)):
            tree(cv, rng.randint(bx, bx + bw - 5), rng.randint(by, by + bh - 5))

    # Pavements first, then buildings back to front so nearer ones overlap.
    for pave in pavements:
        pave["paint"](cv, pave)
    buildings.sort(key=lambda b: (b["y"] + b["d"], b["x"]))
    for b in buildings:
        b["paint"](cv, b)

    # Parks: paths and trees; golf courses get fairways and a flag.
    for park in city["parks"]:
        xs_p = [p[0] for p in park]
        ys_p = [p[1] for p in park]
        x0, x1, y0, y1 = int(min(xs_p)), int(max(xs_p)), int(min(ys_p)), int(max(ys_p))
        area = (x1 - x0) * (y1 - y0)
        pm = mask_of([park], W, H) & land
        if area > 2400 and (x1 - x0) < 40:
            fair = pm & ~grow(~pm, 3)
            cv.img[fair & (noise(W, H, 6) < 0.6)] = C["fairway"]
            for _ in range(3):
                bx, by = rng.randint(x0 + 4, x1 - 6), rng.randint(y0 + 6, y1 - 6)
                if pm[by, bx]:
                    cv.rect(bx, by, 4, 3, C["sand"])
            fx, fy = (x0 + x1) // 2, (y0 + y1) // 2
            cv.rect(fx, fy - 4, 1, 5, C["white"])
            cv.rect(fx + 1, fy - 4, 2, 2, C["red"])
        else:
            midy = (y0 + y1) // 2
            for x in range(x0, x1):
                if pm[midy, min(x, W - 1)]:
                    cv.px(x, midy, C["sand_lt"])
        for ty in range(y0, y1, 6):
            for tx in range(x0, x1, 6):
                jx, jy = tx + rng.randint(0, 3), ty + rng.randint(0, 3)
                if 0 <= jy + 4 < H and 0 <= jx + 4 < W and pm[jy, jx] and pm[jy + 4, jx + 4] and rng.random() < 0.55:
                    tree(cv, jx, jy)

    # Palms along the boulevards.
    for road in city["roads"]:
        if road["title"] not in BOULEVARDS:
            continue
        path = walk(road["path"])
        for i in range(0, len(path) - 1, 16):
            (x, y), (nx, ny) = path[i], path[min(i + 1, len(path) - 1)]
            dx, dy = nx - x, ny - y
            side = (-dy, dx) if (dx or dy) else (1, 0)
            norm = max(1, (side[0] ** 2 + side[1] ** 2) ** 0.5)
            for s in (1, -1):
                px_, py_ = round(x + side[0] / norm * 5 * s), round(y + side[1] / norm * 5 * s)
                if 0 <= px_ < W and 0 <= py_ < H and land[py_, px_]:
                    palm(cv, px_ - 3, py_ - 3)

    # The beach: umbrellas, towels and lifeguard huts.
    ys_b, xs_b = np.nonzero(beach & ~grow(~beach, 1))
    for i in range(0, len(xs_b), 37):
        x, y = int(xs_b[i]), int(ys_b[i])
        r = rng.random()
        if r < 0.5:
            umbrella(cv, x, y, rng.choice([C["red"], C["neon_cyan"], C["neon_pink"], C["gold"]]))
        elif r < 0.65:
            cv.rect(x, y, 2, 1, rng.choice([C["neon_pink"], C["pool"], C["gold"]]))
    for i in range(0, len(xs_b), 290):
        hut(cv, int(xs_b[i]) - 2, int(ys_b[i]) - 5, rng.choice([C["neon_pink"], C["pool"], rgb("#ffe6be")]))

    # Port: containers in rows and cranes on the quay; cruise ships alongside.
    palette = [rgb(c) for c in ["#c9705f", "#4f9f8b", "#c8a06b", "#7d64b8", "#4b84a8", "#e0455a"]]
    for x, y, w, h in city["yards"]:
        x, y, w, h = int(x), int(y), int(w), int(h)
        for cy in range(y + 1, y + h - 2, 3):
            for cx in range(x + 1, x + w - 4, 5):
                if rng.random() < 0.82:
                    color = rng.choice(palette)
                    cv.rect(cx, cy, 4, 2, color)
                    cv.rect(cx, cy, 4, 1, shade(color, 0.25))
        for cx in range(x + 14, x + w - 6, 34):
            crane(cv, cx, y + h - 9)
    ship(cv, 470, 1130)
    ship(cv, 548, 1133)

    # Airfield: terminals and planes.
    if city["airfield"]:
        for i in range(4):
            plane(cv, 40 + i * 24, 640 + (i % 2) * 90)
        cv.rect(20, 760, 50, 10, C["steel"])
        cv.rect(20, 760, 50, 2, C["white"])

    # Bridges and causeways: a deck with rails, lane marks and lamps.
    for bridge in city["causeways"]:
        path = [tuple(p) for p in bridge["path"]]
        deck = mask_of([path], W, H, width=6)
        inner = mask_of([path], W, H, width=4)
        shadow = np.zeros_like(deck)
        shadow[2:, 1:] = deck[:-2, :-1]
        shadow &= water & ~deck
        cv.img[shadow] = (cv.img[shadow] * 0.6).astype(np.uint8)
        cv.img[deck] = C["rail"]
        cv.img[inner] = C["deck"]
        pts = walk(path)
        for i, (x, y) in enumerate(pts):
            if i % 6 < 3:
                cv.px(x, y, C["lane_gold"])
        for i in range(4, len(pts) - 1, 9):
            (x, y), (nx, ny) = pts[i], pts[i + 1]
            dx, dy = nx - x, ny - y
            ox, oy = (-dy, dx)
            s = 1 if (i // 9) % 2 else -1
            cv.px(x + ox * 3 * s, y + oy * 3 * s, C["gold"])

    # Marinas: piers with boats tied up; boats at anchor in the bay.
    for pier in city["piers"]:
        path = [tuple(p) for p in pier]
        m = mask_of([path], W, H, width=2)
        cv.img[m] = C["wood"]
        pts = walk(path)
        for i in range(3, len(pts), 5):
            x, y = pts[i]
            for s in (-3, 2):
                if rng.random() < 0.75:
                    boat(cv, x - 2, y + s, rng.choice([C["neon_cyan"], C["red"], C["gold"], C["pool"]]))
    placed = 0
    while placed < 40:
        x, y = rng.randint(440, 980), rng.randint(300, 1950)
        if water[y, x] and dist[y, x] >= 6 and not deck_near(city, x, y):
            boat(cv, x, y, rng.choice([C["white"], C["neon_cyan"], C["gold"]]))
            placed += 1

    # Cars on the main roads and highways.
    for road in city["roads"]:
        pts = walk(road["path"])
        for i in range(rng.randint(2, 9), len(pts) - 1, rng.randint(14, 22)):
            (x, y), (nx, ny) = pts[i], pts[i + 1]
            if 0 <= y < H and 0 <= x < W and land[y, x]:
                car(cv, x, y, abs(nx - x) >= abs(ny - y), rng.choice(palette + [C["white"], C["gold"]]))

    for x, y in city["lighthouses"]:
        lighthouse(cv, int(x) - 2, int(y) - 10)

    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(cv.img).save(OUT / "miami.png")
    Image.fromarray((ripples * 60).astype(np.uint8)).save(OUT / "miami_ripples.png")
    Image.fromarray(overview(cv.img)).save(OUT / "miami_overview.png")
    print(f"Wrote {OUT}/miami.png ({W}x{H}), {len(buildings)} buildings")


def deck_near(city, x, y):
    for bridge in city["causeways"]:
        for (x0, y0), (x1, y1) in zip(bridge["path"], bridge["path"][1:]):
            dx, dy = x1 - x0, y1 - y0
            t = max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / max(1e-6, dx * dx + dy * dy)))
            if (x - (x0 + dx * t)) ** 2 + (y - (y0 + dy * t)) ** 2 < 100:
                return True
    return False


def overview(img):
    """Halves the map, keeping the most common colour of each 2 x 2 block so
    pixels stay crisp instead of blurring."""
    h, w = img.shape[0] // 2 * 2, img.shape[1] // 2 * 2
    codes = (img[:h, :w, 0].astype(np.int32) << 16) | (img[:h, :w, 1].astype(np.int32) << 8) | img[:h, :w, 2]
    quad = np.stack([codes[0::2, 0::2], codes[0::2, 1::2], codes[1::2, 0::2], codes[1::2, 1::2]], -1)
    counts = (quad[..., :, None] == quad[..., None, :]).sum(-1)
    best = np.take_along_axis(quad, counts.argmax(-1)[..., None], -1)[..., 0]
    return np.stack([(best >> 16) & 255, (best >> 8) & 255, best & 255], -1).astype(np.uint8)


# ---------------------------------------------------------------- buildings

def plan_block(block, style, heights, lots, empty, rng):
    """Splits a block into lots and plans a building on each."""
    x, y, w, h = block
    out = [{"x": x, "y": y, "w": w, "d": h, "fh": 0, "paint": paint_pavement, "style": style}]
    n = rng.randint(*lots)
    widths = []
    left = w - (n - 1)
    for i in range(n):
        part = left // (n - i)
        widths.append(part)
        left -= part
    cursor = x
    for lot_w in widths:
        if rng.random() >= empty:
            lot_h = h if style in ("tower", "tower_low", "warehouse", "port", "deco", "deco_tall") else max(6, h - rng.randint(0, 2))
            inset = 0 if style in ("tower", "tower_low", "warehouse", "port", "deco", "deco_tall", "midrise", "midrise_low") else 1
            out.append({"x": cursor + inset, "y": y + (h - lot_h) + inset, "w": lot_w - inset * 2, "d": lot_h - inset * 2,
                        "fh": rng.randint(*heights), "paint": PAINTERS[style], "style": style, "seed": rng.random()})
        cursor += lot_w + 1
    return out


def paint_pavement(cv, b):
    green = b["style"] in ("house", "village", "mansion", "sparse")
    cv.rect(b["x"] - 1, b["y"] - 1, b["w"] + 2, b["d"] + 2, C["curb"])
    cv.rect(b["x"], b["y"], b["w"], b["d"], C["grass"] if green else C["walk"])
    if green:
        r = random.Random(int(b["x"] * 7 + b["y"]))
        for _ in range(b["w"] * b["d"] // 140):
            tree(cv, r.randint(b["x"], b["x"] + max(0, b["w"] - 5)), r.randint(b["y"], b["y"] + max(0, b["d"] - 5)))


def box(cv, b, wall, roof, windows=True, lit=0.35, window_rows=2):
    """A building in 3/4 view: shadow to the east, front wall, then roof."""
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    if w < 3 or d < 3:
        return
    r = random.Random(int(b["seed"] * 1e6))
    sw = min(5, 1 + fh // 4)
    cv.darken(x + w, y - fh + sw, sw, d + fh - sw, 0.6)
    top = y + d - fh
    cv.rect(x, top, w, fh, wall)
    cv.rect(x, top, 1, fh, shade(wall, 0.12))
    cv.rect(x + w - 1, top, 1, fh, shade(wall, -0.3))
    if windows and fh >= 3:
        for wy in range(top + 1, y + d - 1, window_rows):
            for wx in range(x + 1, x + w - 1, 2):
                cv.px(wx, wy, C["sun"] if r.random() < lit else C["win_dk"])
    cv.rect(x, y - fh, w, d, roof)
    cv.rect(x, y - fh, w, 1, shade(roof, 0.18))
    cv.rect(x, y - fh + d - 1, w, 1, shade(roof, -0.2))
    return r


def paint_tower(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    wall = rgb(r.choice(WALLS["tower"]))
    roof = shade(wall, -0.25) if r.random() < 0.5 else C["steel"]
    rr = box(cv, b, wall, roof, lit=0.42)
    if rr is None:
        return
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    top = y - fh
    for i in range(r.randint(1, 3)):
        ax, ay = x + 2 + r.randint(0, max(0, w - 5)), top + 2 + r.randint(0, max(0, d - 5))
        cv.rect(ax, ay, 2, 2, shade(roof, -0.3))
    if fh >= 20 and w >= 10 and d >= 10:
        cx, cy = x + w // 2 - 2, top + d // 2 - 2
        cv.rect(cx, cy, 5, 5, C["ink"])
        cv.rect(cx + 1, cy + 1, 1, 3, C["gold"])
        cv.rect(cx + 3, cy + 1, 1, 3, C["gold"])
        cv.px(cx + 2, cy + 2, C["gold"])
    if fh >= 16:
        cv.rect(x + w // 2, top - 3, 1, 3, C["rail"])
        cv.px(x + w // 2, top - 4, C["red"])


def paint_deco(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    wall = rgb(r.choice(WALLS["deco"]))
    roof = shade(wall, 0.3)
    rr = box(cv, b, wall, roof, lit=0.3, window_rows=2)
    if rr is None:
        return
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    neon = C["neon_pink"] if r.random() < 0.5 else C["neon_cyan"]
    top = y + d - fh
    cv.rect(x, top, w, 1, neon)
    awning = rgb(r.choice(["#4fb0a8", "#e0457b", "#6e5aa8", "#ff9f6b"]))
    for ax in range(x + 1, x + w - 1):
        cv.px(ax, y + d - 2, awning if ax % 2 else C["white"])
    cv.rect(x + w // 2 - 1, y + d - 1, 2, 1, C["win_dk"])
    if w >= 8:
        cv.rect(x + w // 2, y - fh + 1, 1, d - 2, shade(roof, -0.12))
    if w >= 8 and d >= 7 and r.random() < 0.7:
        pw, ph = min(6, w - 4), min(3, d - 4)
        cv.rect(x + 2, y - fh + 2, pw, ph, C["pool"])
        cv.rect(x + 2, y - fh + 2, pw, 1, C["white"])


def paint_house(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    wall = rgb(r.choice(WALLS["house"]))
    roof = rgb(r.choice(ROOF_TILES)) if r.random() < 0.75 else rgb("#d8d2dc")
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    if w < 3 or d < 3:
        return
    cv.darken(x + w, y - fh + 1, 1, d + fh - 1, 0.6)
    top = y + d - fh
    cv.rect(x, top, w, fh, wall)
    cv.rect(x + w - 1, top, 1, fh, shade(wall, -0.25))
    cv.rect(x + w // 2, y + d - 2, 1, 2, C["wood_dk"])
    if w >= 5:
        cv.px(x + 1, top + 1, C["win_dk"])
        cv.px(x + w - 2, top + 1, C["win_dk"])
    ridge = d // 2
    for ry in range(d):
        tone = shade(roof, 0.18) if ry < ridge else shade(roof, -0.12)
        if ry % 2 == 1:
            tone = shade(tone, -0.08)
        cv.rect(x, y - fh + ry, w, 1, tone)
    cv.rect(x, y - fh + ridge, w, 1, shade(roof, 0.32))
    if d >= 8 and w >= 6 and r.random() < 0.25:
        cv.rect(x + w - 4, y + d + 1, 3, 2, C["pool"])


def paint_warehouse(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    wall = rgb(r.choice(WALLS["warehouse"]))
    roof = rgb("#4f4762")
    rr = box(cv, b, wall, roof, windows=False)
    if rr is None:
        return
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    top = y + d - fh
    stripe = 0
    sx = x + 1
    while sx < x + w - 1:
        width = r.randint(2, 4)
        color = rgb(r.choice(MURALS))
        cv.rect(sx, top + 1, min(width, x + w - 1 - sx), fh - 1, color)
        if fh >= 4 and r.random() < 0.5:
            cv.rect(sx, top + 1 + r.randint(0, fh - 3), min(width, x + w - 1 - sx), 1, rgb(r.choice(MURALS)))
        sx += width
        stripe += 1
    for sy in range(y - fh + 2, y - fh + d - 1, 3):
        cv.rect(x + 2, sy, w - 4, 1, rgb("#8ab0d0"))


def paint_midrise(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    wall = rgb(r.choice(WALLS["midrise"]))
    roof = shade(wall, -0.3)
    rr = box(cv, b, wall, roof, lit=0.3)
    if rr is None:
        return
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    cv.rect(x + 2, y - fh + 2, 2, 3, C["wood"])
    if w > 7:
        cv.rect(x + w - 4, y - fh + d - 4, 2, 2, C["steel"])


def paint_mansion(cv, b):
    r = random.Random(int(b["seed"] * 1e6))
    x, y, w, d, fh = b["x"], b["y"], b["w"], b["d"], b["fh"]
    hw = max(5, w * 2 // 3)
    house = dict(b, w=hw)
    paint_house(cv, dict(house, seed=b["seed"]))
    if w - hw >= 4:
        cv.rect(x + hw + 1, y + 1, w - hw - 2, min(4, d - 2), C["pool"])
        cv.rect(x + hw + 1, y + 1, w - hw - 2, 1, C["white"])
    if r.random() < 0.8:
        palm(cv, x + w - 6, y + d - 6)


def paint_port(cv, b):
    paint_warehouse(cv, b)


PAINTERS = {"tower": paint_tower, "tower_low": paint_tower, "deco": paint_deco, "deco_tall": paint_deco,
            "house": paint_house, "village": paint_house, "warehouse": paint_warehouse, "midrise": paint_midrise,
            "midrise_low": paint_midrise, "mansion": paint_mansion, "sparse": paint_house, "port": paint_port}


# -------------------------------------------------------------------- props

def tree(cv, x, y):
    cv.darken(x + 1, y + 2, 5, 4, 0.6)
    cv.sprite(x, y, [".ddd.", "dtlld", "dttld", "dtttd", ".ddd."],
              {"d": C["tree_dk"], "t": C["tree"], "l": C["tree_lt"]})


def palm(cv, x, y):
    cv.darken(x + 2, y + 2, 6, 5, 0.65)
    cv.sprite(x, y, ["..l.l..", ".lpppl.", "lppdppl", ".pdtdp.", "lppdppl", ".lpppl.", "..l.l.."],
              {"l": C["tree_lt"], "p": C["palm"], "d": C["palm_dk"], "t": C["trunk"]})


def umbrella(cv, x, y, color):
    cv.darken(x + 1, y + 1, 3, 2, 0.75)
    cv.sprite(x, y, ["aba", "bab", ".c."], {"a": color, "b": C["white"], "c": C["wood_dk"]})


def hut(cv, x, y, color):
    cv.darken(x + 1, y + 2, 5, 5, 0.75)
    cv.sprite(x, y, [".rrr.", "rrrrr", "wcwcw", "wwwww", ".l.l.", ".l.l."],
                {"r": shade(color, -0.2), "w": color, "c": C["win_dk"], "l": C["wood"]})


def boat(cv, x, y, color):
    cv.darken(x + 1, y + 1, 5, 2, 0.65)
    cv.sprite(x, y, [".wwww", "wwcww"], {"w": C["white"], "c": color})


def car(cv, x, y, along_x, color):
    if along_x:
        cv.sprite(x - 1, y - 1, ["ccc", "cwc"], {"c": color, "w": C["win_dk"]})
    else:
        cv.sprite(x - 1, y - 1, ["cc", "ww", "cc"], {"c": color, "w": C["win_dk"]})


def crane(cv, x, y):
    cv.sprite(x, y, ["rrrrrrr", ".r...r.", ".r...r.", ".rrrrr.", ".r...r.", ".r...r.", "rr...rr",
                     "...r...", "...r...", "...r..."],
              {"r": C["red"]})


def ship(cv, x, y):
    rows = ["..........................rr..",
            "....wwwwwwwwwwwwwwwwwwwwwwrrw.",
            "..wwbwbwbwbwbwbwbwbwbwbwbwwww.",
            ".wwwwwwwwwwwwwwwwwwwwwwwwwwwww",
            "wwbbbbbbbbbbbbbbbbbbbbbbbbbbww",
            ".wwwwwwwwwwwwwwwwwwwwwwwwwwww."]
    cv.darken(x + 2, y + 2, len(rows[0]), len(rows), 0.6)
    cv.sprite(x, y, rows, {"w": C["white"], "b": rgb("#2a4670"), "r": C["red"]})


def plane(cv, x, y):
    cv.sprite(x, y, ["....w....", "....w....", ".wwwwwww.", "wwwwwwwww", "....w....", "....w....", "...www..."],
              {"w": C["white"]})


def lighthouse(cv, x, y):
    cv.darken(x + 3, y + 3, 3, 9, 0.6)
    cv.sprite(x, y, [".ggg.", ".kkk.", "..w..", ".www.", ".www.", ".www.", ".www.", ".www.", "wwwww", "wwwww"],
              {"g": C["gold"], "k": C["ink"], "w": C["white"]})


if __name__ == "__main__":
    main()
