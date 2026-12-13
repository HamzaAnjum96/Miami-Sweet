"""Builds Miami Pixel, the game's 5 x 7 pixel font, as a TrueType file.

Every glyph is drawn below as rows of '#', top row first: seven rows for the
cap height and an optional eighth row under the baseline. One font pixel is
100 units and the em is 8 pixels, so the font is pixel-exact at sizes 8, 16,
24 and 32. Lower-case letters use the capitals. Run:

    python3 tools/pixel_font.py

It writes assets/fonts/miami_pixel.ttf. The design is ours and ships under
the project's licence.
"""
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

PIXEL = 100
EM = 8 * PIXEL
OUT = Path(__file__).resolve().parent.parent / "assets" / "fonts" / "miami_pixel.ttf"

GLYPHS = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    "J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    # Digits share one width so counters do not jitter; the zero is slashed.
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    "!": ["#", "#", "#", "#", "#", ".", "#"],
    '"': ["#.#", "#.#", "...", "...", "...", "...", "..."],
    "#": [".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#."],
    "$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."],
    "%": ["##...", "##..#", "...#.", "..#..", ".#...", "#..##", "...##"],
    "&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
    "'": ["#", "#", ".", ".", ".", ".", "."],
    "(": ["..#", ".#.", "#..", "#..", "#..", ".#.", "..#"],
    ")": ["#..", ".#.", "..#", "..#", "..#", ".#.", "#.."],
    "*": [".....", "..#..", "#.#.#", ".###.", "#.#.#", "..#..", "....."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    ",": ["..", "..", "..", "..", "..", ".#", ".#", "#."],
    "-": ["...", "...", "...", "###", "...", "...", "..."],
    ".": [".", ".", ".", ".", ".", ".", "#"],
    "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
    ":": [".", ".", "#", ".", ".", "#", "."],
    ";": ["..", "..", ".#", "..", "..", ".#", ".#", "#."],
    "<": ["...#", "..#.", ".#..", "#...", ".#..", "..#.", "...#"],
    "=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
    ">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "@": [".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".###."],
    "[": ["##", "#.", "#.", "#.", "#.", "#.", "##"],
    "]": ["##", ".#", ".#", ".#", ".#", ".#", "##"],
    "_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
    "·": [".", ".", ".", "#", ".", ".", "."],
    "×": [".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "....."],
    "…": [".....", ".....", ".....", ".....", ".....", ".....", "#.#.#"],
    "→": [".....", "...#.", "....#", "#####", "....#", "...#.", "....."],
    "←": [".....", ".#...", "#....", "#####", "#....", ".#...", "....."],
    "−": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
    "–": ["....", "....", "....", "####", "....", "....", "...."],
    "—": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
}
ACCENTS = {
    "Á": ("A", "..##."), "É": ("E", "..##."), "Í": ("I", ".##"),
    "Ó": ("O", "..##."), "Ú": ("U", "..##."), "Ü": ("U", ".#.#."),
    "Ñ": ("N", ".##.#"),
}
SPACE_WIDTH = 2


def glyph_name(char: str) -> str:
    return "uni%04X" % ord(char)


def draw(rows: list[str], height: int = 7):
    pen = TTGlyphPen(None)
    for r, row in enumerate(rows):
        top = (height - r) * PIXEL
        bottom = top - PIXEL
        x = 0
        while x < len(row):
            if row[x] != "#":
                x += 1
                continue
            start = x
            while x < len(row) and row[x] == "#":
                x += 1
            pen.moveTo((start * PIXEL, bottom))
            pen.lineTo((start * PIXEL, top))
            pen.lineTo((x * PIXEL, top))
            pen.lineTo((x * PIXEL, bottom))
            pen.closePath()
    return pen.glyph()


def build() -> None:
    glyph_rows = GLYPHS | {char: [accent, *GLYPHS[base]] for char, (base, accent) in ACCENTS.items()}
    for char, rows in glyph_rows.items():
        width = len(rows[0])
        assert all(len(row) == width for row in rows), char
        assert len(rows) in (7, 8), char
    order = [".notdef", "space"] + [glyph_name(c) for c in glyph_rows]
    glyphs = {".notdef": draw(["###", "#.#", "#.#", "#.#", "#.#", "#.#", "###"]), "space": TTGlyphPen(None).glyph()}
    metrics = {".notdef": (4 * PIXEL, 0), "space": ((SPACE_WIDTH + 1) * PIXEL, 0)}
    cmap = {32: "space", 0xA0: "space"}
    for char, rows in glyph_rows.items():
        name = glyph_name(char)
        glyphs[name] = draw(rows, 8 if char in ACCENTS else 7)
        # The first column of every glyph starts at x = 0, so the left side bearing
        # is the leftmost lit pixel.
        lit = [row.index("#") for row in rows if "#" in row]
        metrics[name] = ((len(rows[0]) + 1) * PIXEL, min(lit) * PIXEL if lit else 0)
        cmap[ord(char)] = name
        if char.isalpha() and char.isupper():
            cmap[ord(char.lower())] = name
    builder = FontBuilder(EM, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap(cmap)
    builder.setupGlyf(glyphs)
    builder.setupHorizontalMetrics(metrics)
    builder.setupHorizontalHeader(ascent=8 * PIXEL, descent=-2 * PIXEL)
    builder.setupNameTable({"familyName": "Miami Pixel", "styleName": "Regular"})
    builder.setupOS2(sTypoAscender=8 * PIXEL, sTypoDescender=-2 * PIXEL, sTypoLineGap=0,
            usWinAscent=8 * PIXEL, usWinDescent=2 * PIXEL, sxHeight=7 * PIXEL, sCapHeight=7 * PIXEL)
    builder.setupPost()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    builder.save(str(OUT))
    print("Wrote", OUT.relative_to(OUT.parent.parent.parent), "with", len(glyph_rows), "glyphs")


if __name__ == "__main__":
    build()
