"""Play the normal touch UI on an installed debug APK and check saved outcomes."""
import hashlib
import io
import json
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from collections import Counter, deque
from pathlib import Path

from PIL import Image

PACKAGE = "games.miamisweet.streetjobs"
SCREEN_DIR = Path("build/screens")
CORAL = (255, 159, 137)
MINT = (133, 230, 205)
PINK = (251, 125, 163)
# The main fill of the Maps and Messages tiles in assets/pixel/app_*.png.
MAPS_TILE = (76, 214, 195)
MESSAGES_TILE = (253, 119, 159)


def adb(*args, check=True):
    return subprocess.run(["adb", *args], capture_output=True, check=check).stdout


def launch():
    adb("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1")

def dismiss_fullscreen_hint():
    path = "/data/local/tmp/miami-window.xml"
    adb("shell", "uiautomator", "dump", path, check=False)
    raw = adb("exec-out", "cat", path, check=False)
    try:
        root = ET.fromstring(raw)
    except ET.ParseError:
        return
    for node in root.iter("node"):
        if node.get("text", "").casefold() == "got it" and node.get("package") in {"android", "com.android.systemui"}:
            x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.attrib["bounds"]))
            adb("shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2))
            return


def screenshot():
    return Image.open(io.BytesIO(adb("exec-out", "screencap", "-p"))).convert("RGB")


def wait_for(check, seconds=22):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        result = check()
        if result:
            return result
        time.sleep(0.35)
    img = screenshot()
    img.save(SCREEN_DIR / "last-screen.png")
    report(img)
    raise RuntimeError("Timed out waiting for " + check.__name__)


def report(img):
    """What was on screen and what the app was doing, for the job log:
    screenshots only reach the artifacts."""
    common = Counter(img.resize((img.width // 6, img.height // 6)).getdata()).most_common(5)
    print("Screen", img.size, "most common colours", common)
    for name, colour in (("maps tile", MAPS_TILE), ("messages tile", MESSAGES_TILE), ("mint", MINT), ("coral", CORAL)):
        print(" ", name, "fills (area, box):", sorted(colour_boxes(img, colour), reverse=True)[:5])
    print("App process:", adb("shell", "pidof", PACKAGE, check=False).decode().strip() or "not running")
    record = state()
    print("Completed starter offers:", [flag for flag in record.get("flags", {}) if flag.startswith("done:tut_")])
    print("Running jobs:", [deal["job"] for deal in record.get("contracts", [])])
    for line in adb("shell", "dumpsys", "window", check=False).decode(errors="replace").splitlines():
        if "mCurrentFocus" in line:
            print("Focus:", line.strip())
            break
    log = adb("logcat", "-d", "-t", "600", check=False).decode(errors="replace").splitlines()
    wanted = [line for line in log if re.search(r"godot|AndroidRuntime|FATAL|ANR|SCRIPT ERROR|USER ERROR", line, re.I)]
    print("Log lines about the app:")
    for line in wanted[-40:]:
        print("  ", line[:220])


def state():
    good = []
    for slot in range(2):
        raw = adb("exec-out", "run-as", PACKAGE, "cat", f"files/street-{slot}.save", check=False)
        try:
            envelope = json.loads(raw)
            if hashlib.sha256(envelope["payload"].encode()).hexdigest() == envelope["hash"]:
                good.append(json.loads(envelope["payload"]))
        except (ValueError, KeyError, UnicodeDecodeError):
            continue
    return max(good, key=lambda record: record["revision"]) if good else {}


def colour_boxes(image, colour=CORAL):
    # Locate solid fills of one colour: buttons, map pins, app tiles.
    small = image.resize((image.width // 2, image.height // 2))
    pixels = small.load()
    available = {
        (x, y)
        for y in range(10, small.height - 6)
        for x in range(small.width)
        if all(abs(value - target) < 8 for value, target in zip(pixels[x, y], colour))
    }
    boxes = []
    while available:
        first = available.pop()
        queue = deque([first])
        left = right = first[0]
        top = bottom = first[1]
        area = 0
        while queue:
            x, y = queue.popleft()
            area += 1
            left, right = min(left, x), max(right, x)
            top, bottom = min(top, y), max(bottom, y)
            for pt in ((x-1,y), (x+1,y), (x,y-1), (x,y+1)):
                if pt in available:
                    available.remove(pt)
                    queue.append(pt)
        if area > 18:
            boxes.append((area, left*2, top*2, (right+1)*2, (bottom+1)*2))
    return boxes


def locate_control(kind, colour=CORAL):
    """Find the drawer action or the collect button on the ticket."""
    img = screenshot()
    minimum_width = .28 if kind == "ticket" else .55
    minimum_y = .82 if kind == "ticket" else .4
    found = [b for b in colour_boxes(img, colour)
             if b[3]-b[1] > img.width*minimum_width and b[4]-b[2] > 23 and b[2] > img.height*minimum_y]
    if found:
        _, x1, y1, x2, y2 = max(found)
        return (x1+x2)//2, (y1+y2)//2
    return None


def app_tile(colour):
    """The centre of a home-screen app tile whose fill is this colour: a
    roughly square region around the tile's picture, unlike text or a wide
    button. Tiles are 64 units, 128 px on the 2x emulator screen. A tile's
    picture can split its fill into pieces, so pieces that touch the same
    tile are joined first."""
    img = screenshot()
    groups = []
    for area, x1, y1, x2, y2 in sorted(colour_boxes(img, colour), reverse=True):
        for g in groups:
            if x1 < g[3] + 24 and x2 > g[1] - 24 and y1 < g[4] + 24 and y2 > g[2] - 24:
                g[0] += area
                g[1], g[2], g[3], g[4] = min(g[1], x1), min(g[2], y1), max(g[3], x2), max(g[4], y2)
                break
        else:
            groups.append([area, x1, y1, x2, y2])
    for area, x1, y1, x2, y2 in sorted(groups, reverse=True):
        w, h = x2 - x1, y2 - y1
        if 80 <= w <= 150 and 0.75 <= w / h <= 1.4 and area * 4 > 0.15 * w * h:
            return (x1+x2)//2, (y1+y2)//2
    return None


def open_app(colour):
    x, y = wait_for(lambda: app_tile(colour), 45)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(1.2)


def map_pins(img):
    """Centres of solid coral map pins (about 30 px circles) in the map area."""
    return [((x1+x2)//2, (y1+y2)//2) for _, x1, y1, x2, y2 in colour_boxes(img)
            if 19 <= x2-x1 <= 49 and 19 <= y2-y1 <= 49 and img.height*.08 < y1 < img.height*.62]


def act_until(label, check, kind="button", colour=CORAL, seconds=30):
    """Allow the software GPU to draw and receive a touch before retrying."""
    def action():
        saved = check()
        if saved:
            return saved
        point = locate_control(kind, colour)
        if point:
            x, y = map(str, point)
            adb("shell", "input", "swipe", x, y, x, y, "300")
            time.sleep(1)
        return None

    action.__name__ = label
    return wait_for(action, seconds)


def main():
    SCREEN_DIR.mkdir(parents=True, exist_ok=True)
    adb("shell", "settings", "put", "secure", "immersive_mode_confirmations", "confirmed")
    launch()
    time.sleep(2)
    dismiss_fullscreen_hint()
    # The phone opens on its home screen; Maps is the mint tile.
    # A cold first start compiles shaders on a software GPU, so allow it time.
    wait_for(lambda: app_tile(MAPS_TILE), 90)
    screenshot().save(SCREEN_DIR / "01-home.png")
    open_app(MAPS_TILE)
    wait_for(lambda: locate_control("button"), 30)
    screenshot().save(SCREEN_DIR / "02-maps.png")
    # The tutorial: each step's sheet has one coral button, and the map glides to the next stop.
    for flag in ("done:tut_meet", "done:tut_pickup", "done:tut_sale"):
        act_until(flag, lambda: state().get("flags", {}).get(flag))
    result = state()
    assert (result["cash"], result["stock"].get("baggie"), result["rep"]) == (45, 0, 20), result
    assert any(text["contact"] == "lio" for text in result.get("inbox", [])), "Lio's texts are saved"
    screenshot().save(SCREEN_DIR / "03-first-sale.png")
    # Tide Pier is suggested next: a pickup now costs cash up front.
    deal = act_until("the paid pickup", lambda: (state().get("contracts") or [None])[0])
    assert deal["job"] == "pier_pickup" and state()["cash"] == 15, deal
    adb("shell", "am", "force-stop", PACKAGE)
    remaining = int(deal["due"]) - int(adb("shell", "date", "+%s"))
    time.sleep(max(0, remaining)+1)
    launch()
    # Back on the home screen after a restart; Maps opens on the job that is ready.
    open_app(MAPS_TILE)
    wait_for(lambda: locate_control("ticket", MINT), 45)
    screenshot().save(SCREEN_DIR / "04-ready-to-collect.png")
    final = act_until("the pickup collection", lambda: state() if state().get("stock", {}).get("baggie") == 3 else None,
                      "ticket", MINT)
    assert final["cash"] == 15 and not final["contracts"] and final["rep"] == 23, final

    # Tap a pin on the map. Tide Pier is centred (now waiting for cash), and
    # Palm Arcade is the nearest coral pin to its left, ready for a sale.
    def arcade_pin():
        img = screenshot()
        left = [p for p in map_pins(img) if p[0] < img.width/2 - 40]
        return max(left, key=lambda p: p[0]) if left else None
    x, y = wait_for(arcade_pin)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(1)
    screenshot().save(SCREEN_DIR / "04A-sale-drawer.png")
    sale = act_until("the arcade sale", lambda: (state().get("contracts") or [None])[0])
    assert sale["job"] == "arcade_sale" and state()["stock"]["baggie"] == 2, sale

    # Drag the map and check it moved.
    before = screenshot()
    top, bottom = int(before.height*.15), int(before.height*.42)
    adb("shell", "input", "swipe", str(before.width//2), str(top+60), str(before.width//2 + 120), str(top+60), "300")
    time.sleep(1)
    after = screenshot()
    moved = sum(1 for xy in ((x, y) for x in range(0, before.width, 9) for y in range(top, bottom, 9))
                if before.getpixel(xy) != after.getpixel(xy))
    assert moved > 200, moved
    screenshot().save(SCREEN_DIR / "05-map-dragged.png")

    # How smoothly the map runs: debug builds log the frame rate every 5 s while
    # Maps is open. This emulator draws in software, so phones do better.
    time.sleep(11)
    log = adb("logcat", "-d", "-s", "godot:I", check=False).decode(errors="replace")
    rates = [int(n) for n in re.findall(r"map fps (\d+)", log)]
    print("Map frames per second on the emulator (software GPU, 720 x 1600):", rates[-4:])

    wallet = state()["cash"]
    wait_for(lambda: locate_control("ticket", MINT), 30)
    screenshot().save(SCREEN_DIR / "05A-sale-ticket.png")
    def sale_paid():
        record = state()
        return record if record and not record["contracts"] else None

    paid = act_until("the sale collection", sale_paid, "ticket", MINT)
    assert paid["cash"] == wallet + sale["reward"]["cash"] and paid["stock"]["baggie"] == 2, paid

    # Android Back closes Maps and returns to the home screen, without quitting.
    adb("shell", "input", "keyevent", "4")
    wait_for(lambda: app_tile(MAPS_TILE), 20)
    screenshot().save(SCREEN_DIR / "06-home.png")
    open_app(MESSAGES_TILE)
    time.sleep(1)
    screenshot().save(SCREEN_DIR / "07-messages.png")
    adb("shell", "input", "keyevent", "4")
    wait_for(lambda: app_tile(MAPS_TILE), 20)
    print("Android API", adb("shell", "getprop", "ro.build.version.sdk").decode().strip(),
          "passed the home screen, the starter offers, a paid pickup across process death, a pin tap,",
          "the offer drawer, the sale ticket, a map drag and Back to the home screen.")


if __name__ == "__main__":
    main()
