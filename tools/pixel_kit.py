"""Small drawing kit for the game's pixel art: a numpy RGBA canvas with
hard-edged shapes, sprites from ASCII rows, outlines and dithering. Used by
tools/pixel_scenes.py."""
import math
import random

import numpy as np
from PIL import Image, ImageDraw


def rgba(c, alpha=255):
    if isinstance(c, tuple):
        return c if len(c) == 4 else (*c, alpha)
    s = c.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), alpha)


def mix(a, b, t):
    a, b = rgba(a), rgba(b)
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


class Art:
    def __init__(self, w, h, fill=None):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)
        if fill is not None:
            self.a[:, :] = rgba(fill)

    # --- basic shapes -----------------------------------------------------
    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = rgba(c)

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return tuple(int(v) for v in self.a[y, x])
        return (0, 0, 0, 0)

    def rect(self, x, y, w, h, c):
        x0, y0, x1, y1 = max(0, x), max(0, y), min(self.w, x + w), min(self.h, y + h)
        if x1 > x0 and y1 > y0:
            self.a[y0:y1, x0:x1] = rgba(c)

    def hline(self, x, y, w, c):
        self.rect(x, y, w, 1, c)

    def vline(self, x, y, h, c):
        self.rect(x, y, 1, h, c)

    def frame(self, x, y, w, h, c):
        self.hline(x, y, w, c)
        self.hline(x, y + h - 1, w, c)
        self.vline(x, y, h, c)
        self.vline(x + w - 1, y, h, c)

    def disc(self, cx, cy, r, c, top=None, bottom=None):
        """A filled pixel circle centred on (cx, cy), optionally only rows in [top, bottom)."""
        for dy in range(-r, r + 1):
            y = cy + dy
            if (top is not None and y < top) or (bottom is not None and y >= bottom):
                continue
            half = int(math.floor(math.sqrt(max(0.0, r * r - dy * dy)) + 0.4))
            self.hline(cx - half, y, half * 2 + 1, c)

    def poly(self, points, c):
        mask = Image.new("1", (self.w, self.h), 0)
        ImageDraw.Draw(mask).polygon([(round(x), round(y)) for x, y in points], fill=1)
        self.apply(np.array(mask, dtype=bool), c)

    def line(self, x0, y0, x1, y1, c, width=1):
        mask = Image.new("1", (self.w, self.h), 0)
        ImageDraw.Draw(mask).line([(round(x0), round(y0)), (round(x1), round(y1))], fill=1, width=width)
        self.apply(np.array(mask, dtype=bool), c)

    def apply(self, mask, c):
        col = rgba(c)
        if col[3] == 255:
            self.a[mask] = col
        else:
            self.blend(mask, col)

    def blend(self, mask, col):
        base = self.a[mask].astype(np.float32)
        t = col[3] / 255.0
        base[:, :3] = base[:, :3] * (1 - t) + np.array(col[:3], np.float32) * t
        base[:, 3] = np.maximum(base[:, 3], col[3])
        self.a[mask] = base.astype(np.uint8)

    # --- sprites and masks ------------------------------------------------
    def sprite(self, x, y, rows, palette, flip=False):
        """Draws ASCII rows; each character is a palette key and '.' is clear."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row[::-1] if flip else row):
                if ch != "." and ch != " ":
                    self.px(x + i, y + j, palette[ch])

    def mask_of(self, alpha_min=1):
        return self.a[:, :, 3] >= alpha_min

    def outline(self, mask, c, diagonal=False):
        """Colours the clear pixels next to a mask."""
        m = mask
        ring = np.zeros_like(m)
        ring[1:, :] |= m[:-1, :]
        ring[:-1, :] |= m[1:, :]
        ring[:, 1:] |= m[:, :-1]
        ring[:, :-1] |= m[:, 1:]
        if diagonal:
            ring[1:, 1:] |= m[:-1, :-1]
            ring[1:, :-1] |= m[:-1, 1:]
            ring[:-1, 1:] |= m[1:, :-1]
            ring[:-1, :-1] |= m[1:, 1:]
        ring &= ~m
        self.apply(ring, c)

    def paste(self, other, x, y):
        """Alpha-over another Art at (x, y)."""
        h, w = other.h, other.w
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + w), min(self.h, y + h)
        if x1 <= x0 or y1 <= y0:
            return
        src = other.a[y0 - y:y1 - y, x0 - x:x1 - x].astype(np.float32)
        dst = self.a[y0:y1, x0:x1].astype(np.float32)
        t = src[:, :, 3:4] / 255.0
        out = dst.copy()
        out[:, :, :3] = dst[:, :, :3] * (1 - t) + src[:, :, :3] * t
        out[:, :, 3:4] = np.maximum(dst[:, :, 3:4], src[:, :, 3:4])
        self.a[y0:y1, x0:x1] = out.astype(np.uint8)

    # --- fills ------------------------------------------------------------
    def bands(self, y0, colours, heights, x=0, w=None, dither=2):
        """Horizontal colour bands from y0 down, with a checker dither row
        pair between neighbours."""
        w = self.w if w is None else w
        y = y0
        for k, (c, h) in enumerate(zip(colours, heights)):
            self.rect(x, y, w, h, c)
            if k > 0 and dither:
                prev = colours[k - 1]
                for dy in range(dither):
                    for i in range(x, x + w):
                        if (i + dy) % 2 == 0:
                            self.px(i, y + dy, prev)
            y += h
        return y

    def save(self, path, scale=1):
        im = Image.fromarray(self.a, "RGBA")
        if scale != 1:
            im = im.resize((self.w * scale, self.h * scale), Image.NEAREST)
        im.save(path)


def bezier(p0, p1, p2, steps):
    out = []
    for k in range(steps + 1):
        t = k / steps
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        out.append((x, y))
    return out


def seeded(seed):
    return random.Random(seed)
