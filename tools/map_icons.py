"""Draw the Maps drawer's starter landmarks and baggie at native pixel size."""
from pathlib import Path

from pixel_kit import Art


OUT = Path(__file__).resolve().parents[1] / "assets" / "pixel" / "map_ui"
INK = "#110d20"
WOOD = "#774753"
CREAM = "#fff0b3"
LIGHT = "#ffd477"
AMBER = "#d9874d"


def lit_window(art, x, y, width, height):
    art.rect(x - 1, y - 1, width + 2, height + 2, WOOD)
    art.rect(x, y, width, height, AMBER)
    art.rect(x, y, width - 1, height - 1, LIGHT)
    art.rect(x, y, 1, height - 2, CREAM)
    art.hline(x, y + height // 2, width, "#f3be6d")


def tide_pier():
    art = Art(32, 32)
    art.rect(3, 29, 25, 2, "#273149")
    for x in (5, 13, 24):
        art.rect(x, 25, 3, 5, WOOD)
        art.vline(x, 25, 4, "#c89161")
    art.rect(4, 15, 23, 10, "#393149")
    art.rect(6, 15, 19, 10, "#9b6f5d")
    for x in (8, 14, 20):
        lit_window(art, x, 17, 4, 6)
    art.rect(2, 24, 28, 4, WOOD)
    art.hline(2, 24, 28, LIGHT)
    art.hline(3, 25, 26, "#bb875e")
    art.poly([(3, 14), (10, 6), (21, 6), (28, 14), (28, 16), (3, 16)], "#27565f")
    art.poly([(4, 13), (10, 7), (20, 7), (25, 13)], "#60bdac")
    art.hline(10, 7, 10, "#baf4ce")
    art.hline(8, 9, 13, "#83d6bd")
    art.hline(6, 11, 16, "#69c5b7")
    art.hline(3, 14, 24, "#9ae6ca")
    art.outline(art.mask_of(), INK)
    return art


def palm_arcade():
    art = Art(32, 32)
    art.hline(4, 29, 25, "#5a3951")
    art.poly([(7, 21), (26, 18), (28, 24), (25, 29), (8, 29)], "#805252")
    art.poly([(19, 9), (29, 17), (29, 25), (24, 28), (24, 18)], "#624155")
    for x in (9, 14, 19):
        lit_window(art, x, 22, 3, 5)
    art.poly([(7, 19), (18, 8), (28, 14), (29, 18), (6, 23)], "#143d56")
    art.poly([(7, 19), (18, 9), (24, 12), (14, 18)], "#1d7591")
    art.line(10, 18, 19, 10, "#42adbb")
    art.line(13, 18, 21, 11, "#358eab")
    art.line(7, 20, 27, 15, "#57d0cd")
    for x, y, colour in ((8, 21, LIGHT), (11, 20, "#f77067"), (14, 19, CREAM),
                          (17, 19, "#69c5a4"), (20, 18, CREAM), (23, 17, "#ef696d")):
        art.rect(x, y, 3, 3, colour)
    art.rect(24, 11, 6, 16, "#683557")
    art.rect(25, 11, 4, 15, "#c13b88")
    art.vline(25, 12, 13, "#fc72b9")
    for y in (13, 17, 21):
        art.hline(26, y, 2, "#ffe0e5")
        art.px(27, y + 1, "#fcb1d4")
    art.line(5, 29, 7, 13, "#bd8264", 2)
    art.line(7, 13, 5, 26, WOOD)
    art.line(7, 13, 2, 11, "#27695c", 2)
    art.line(7, 13, 3, 15, "#498d62", 2)
    art.line(7, 12, 11, 8, "#79bd76", 2)
    art.line(8, 12, 13, 13, "#498d62", 2)
    art.px(7, 12, "#b3d990")
    art.outline(art.mask_of(), INK)
    return art


def night_window():
    art = Art(32, 32)
    art.rect(3, 26, 26, 3, "#64475c")
    art.hline(4, 26, 24, "#d8a477")
    art.rect(5, 17, 22, 9, "#985653")
    art.rect(6, 17, 14, 9, "#b96952")
    lit_window(art, 8, 19, 9, 6)
    art.vline(12, 19, 6, "#a55e4c")
    art.rect(20, 18, 5, 8, WOOD)
    art.rect(21, 19, 3, 5, "#46627b")
    art.px(21, 19, "#84c0ba")
    art.px(23, 24, LIGHT)
    art.rect(6, 7, 20, 7, "#754353")
    art.hline(6, 7, 20, "#bf7864")
    art.hline(6, 8, 20, "#9d584f")
    art.hline(9, 10, 14, "#deaa81")
    art.poly([(6, 12), (25, 12), (29, 17), (29, 19), (3, 19), (3, 17)], "#ab4651")
    for x in (6, 13, 20):
        art.poly([(x, 12), (x + 3, 12), (x + 4, 17), (x, 17)], "#ffcc9e")
    art.hline(5, 12, 21, "#ec9078")
    art.hline(4, 18, 24, "#cf6359")
    art.hline(8, 18, 4, CREAM)
    art.hline(15, 18, 4, CREAM)
    art.hline(23, 18, 4, CREAM)
    art.outline(art.mask_of(), INK)
    return art


def baggie():
    art = Art(13, 14)
    art.poly([(2, 0), (11, 0), (11, 4), (12, 12), (10, 13), (1, 13), (0, 11), (2, 4)], "#765c87")
    art.hline(2, 0, 10, "#e0c6e2")
    art.hline(2, 1, 10, "#f47884")
    art.hline(2, 2, 10, "#ac465e")
    art.hline(3, 3, 7, "#9587b4")
    art.poly([(1, 11), (3, 10), (5, 10), (7, 8), (10, 9), (11, 12), (2, 12)], "#e3bc9b")
    art.poly([(2, 11), (5, 10), (7, 8), (9, 9), (10, 11)], "#ffe9bd")
    art.px(5, 6, "#c6b5d1")
    art.px(8, 5, "#c6b5d1")
    return art


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for draw in (tide_pier, palm_arcade, night_window, baggie):
        draw().save(OUT / f"{draw.__name__}.png")
