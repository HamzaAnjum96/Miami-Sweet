"""Draw the Messages and Real Estate artwork at native resolution."""

from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path("assets/pixel/portraits")
INK = "#241832"
CLOTHES = {
    "lio": ("#753d52", "#dc8c60", "#ec7f78"),
    "nico": ("#533e7c", "#aa684e", "#b59cf2"),
    "rosa": ("#78503f", "#d69863", "#e6b778"),
    "marco": ("#465a77", "#b97554", "#739eb3"),
    "dina": ("#356a67", "#8d5040", "#85e6cd"),
    "sunset": ("#603b6a", "#f6cf83", "#ff90a8"),
}


def portrait(name, background, skin, jacket):
    image = Image.new("RGBA", (18, 18))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((0, 0, 17, 17), radius=2, fill=background)
    if name == "sunset":
        draw.rectangle((3, 13, 14, 14), fill=INK)
        draw.rectangle((3, 9, 14, 12), fill=jacket)
        draw.rectangle((6, 6, 12, 8), fill=jacket)
        draw.rectangle((8, 7, 11, 8), fill=INK)
        draw.rectangle((13, 10, 14, 10), fill=skin)
        draw.rectangle((5, 12, 6, 13), fill=INK)
        draw.rectangle((11, 12, 12, 13), fill=INK)
        draw.rectangle((2, 5, 4, 5), fill=skin)
        return image

    # Jacket, neck and profile, followed by details specific to the contact.
    draw.polygon([(2, 17), (2, 15), (5, 13), (12, 13), (15, 15), (15, 17)], fill=jacket)
    draw.rectangle((7, 12, 10, 15), fill=skin)
    if name == "dina":
        draw.rectangle((4, 4, 12, 12), fill=INK)
        draw.rectangle((3, 7, 5, 13), fill=INK)
    draw.polygon([(6, 5), (11, 5), (12, 7), (12, 11), (10, 13), (7, 13), (5, 11), (5, 7)], fill=skin)
    draw.point((7, 8), fill=INK)
    draw.point((10, 8), fill=INK)
    draw.point((9, 11), fill="#6b3b3c")
    if name == "lio":
        draw.polygon([(4, 7), (4, 5), (7, 3), (11, 3), (13, 5), (13, 6), (8, 6), (6, 8)],
                     fill=INK)
        draw.line((9, 15, 9, 17), fill=INK)
    elif name == "nico":
        draw.rectangle((5, 3, 11, 5), fill="#8e496e")
        draw.rectangle((4, 5, 13, 6), fill=jacket)
        draw.point((5, 10), fill="#ffe89f")
    elif name == "rosa":
        draw.rectangle((5, 4, 12, 6), fill="#e6c7b3")
        draw.rectangle((5, 3, 8, 4), fill="#fff1d6")
        draw.line((6, 8, 11, 8), fill=INK)
        draw.rectangle((7, 15, 10, 17), fill="#ffefcb")
    elif name == "marco":
        draw.rectangle((5, 4, 11, 6), fill="#253f62")
        draw.rectangle((4, 6, 13, 7), fill="#29486c")
        draw.line((7, 12, 11, 12), fill="#6f433c", width=2)
    elif name == "dina":
        draw.polygon([(4, 5), (6, 3), (10, 3), (12, 4), (9, 5), (6, 8), (4, 8)], fill=INK)
        draw.point((5, 11), fill="#ffe89f")
        draw.point((12, 11), fill="#ffe89f")
    return image


SKIES = {
    "stash_flat": ("#322343", "#993f67", "#f0a06f"),
    "lockup": ("#24233c", "#70516f", "#d89a85"),
    "safe_house": ("#292c4f", "#9b5771", "#feb88e"),
    "body_shop": ("#29234c", "#7b4872", "#f8a87f"),
    "warehouse": ("#262d4d", "#664969", "#e99b82"),
}


def building(name):
    image = Image.new("RGB", (128, 48))
    draw = ImageDraw.Draw(image)
    dark, middle, sunset = SKIES[name]
    for y in range(40):
        draw.line((0, y, 127, y), fill=dark if y < 12 else middle if y < 30 else sunset)
    draw.ellipse((91, 10, 111, 30), fill=sunset)
    for y in (21, 24, 27):
        draw.line((91, y, 111, y), fill=middle)
    for x in range(2, 128, 7):
        top = 27 + x * 7 % 10
        draw.rectangle((x, top, x + 5, 39), fill="#543452")
    draw.rectangle((0, 40, 127, 47), fill="#211932")
    draw.line((0, 43, 127, 43), fill="#50405b")
    return image, draw


def windows(draw, x, y, count, step, color):
    for k in range(count):
        left = x + k * step
        draw.rectangle((left, y, left + 4, y + 4), fill=color)
        draw.line((left + 2, y, left + 2, y + 4), fill="#4b3c5e")


def shutter(draw, x, y, width):
    draw.rectangle((x, y, x + width, 39), fill="#555272")
    for band in range(y + 2, 39, 3):
        draw.line((x, band, x + width, band), fill="#323052")


def listing(name):
    image, draw = building(name)
    if name == "stash_flat":
        draw.rectangle((26, 13, 79, 39), fill="#d58382")
        draw.rectangle((31, 10, 74, 13), fill="#f1ae96")
        draw.rectangle((24, 21, 81, 22), fill="#714168")
        draw.rectangle((24, 30, 81, 31), fill="#714168")
        windows(draw, 32, 15, 5, 9, "#ffe0a1")
        windows(draw, 32, 24, 5, 9, "#b9e8d4")
        draw.rectangle((50, 34, 57, 39), fill=INK)
    elif name == "safe_house":
        draw.polygon([(26, 23), (46, 11), (69, 22), (84, 22), (96, 30), (26, 30)], fill="#94506c")
        draw.rectangle((27, 24, 92, 39), fill="#dec290")
        draw.line((27, 24, 92, 24), fill="#ffe6be")
        windows(draw, 34, 29, 5, 11, "#527e87")
        draw.rectangle((54, 30, 61, 39), fill="#604459")
        for x in (16, 20, 99, 104):
            draw.ellipse((x - 4, 34, x + 4, 40), fill="#42716c")
    elif name == "warehouse":
        draw.rectangle((15, 20, 112, 39), fill="#79839a")
        draw.polygon([(13, 21), (25, 14), (102, 14), (114, 21)], fill="#465370")
        for x in (24, 46, 68, 90):
            shutter(draw, x, 26, 14)
        draw.line((16, 23, 111, 23), fill="#c1afa3")
        for x in (18, 40, 62, 84, 107):
            draw.rectangle((x, 37, x + 2, 40), fill="#ecc776")
    elif name == "lockup":
        draw.rectangle((34, 20, 86, 39), fill="#9a776e")
        draw.rectangle((29, 18, 92, 21), fill="#58425a")
        shutter(draw, 45, 24, 32)
        draw.rectangle((82, 24, 85, 26), fill="#ffa667")
        for x in (18, 24, 93, 99, 105):
            draw.line((x, 29, x, 40), fill="#716273")
        draw.line((18, 31, 34, 31), fill="#716273")
        draw.line((87, 31, 107, 31), fill="#716273")
    else:
        draw.rectangle((16, 17, 105, 39), fill="#58456e")
        draw.rectangle((22, 14, 100, 18), fill="#79608b")
        draw.rectangle((23, 18, 98, 20), fill="#88ded4")
        for x in (25, 50, 75):
            shutter(draw, x, 25, 17)
        draw.line((12, 40, 109, 40), fill="#b69783")
    return image


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, palette in CLOTHES.items():
        portrait(name, *palette).save(OUT / f"{name}.png")
    listings = OUT.parent / "listings"
    listings.mkdir(parents=True, exist_ok=True)
    for name in SKIES:
        listing(name).save(listings / f"{name}.png")
