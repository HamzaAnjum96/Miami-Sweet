"""Play the normal touch UI on an installed debug APK and check saved outcomes."""
import argparse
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
STASH_TILE = (180, 151, 244)
ESTATE_TILE = (255, 189, 104)
CALENDAR_TILE = ((255, 243, 207), (255, 112, 134))
SETTINGS_TILE = (173, 164, 212)
# The phone's id for each tile: debug builds log "screen <id>" when its app opens.
APP_IDS = {MAPS_TILE: "maps", MESSAGES_TILE: "messages", ESTATE_TILE: "estate", STASH_TILE: "stash",
           CALENDAR_TILE[0]: "calendar", SETTINGS_TILE: "settings"}
SURFACE = (51, 40, 68)
LIO_UNREAD = (51, 37, 58)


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


def read_save(raw):
    try:
        envelope = json.loads(raw)
        if hashlib.sha256(envelope["payload"].encode()).hexdigest() == envelope["hash"]:
            return json.loads(envelope["payload"])
    except (ValueError, KeyError, TypeError, AttributeError):
        pass
    return {}


def state():
    slots = [read_save(adb("exec-out", "run-as", PACKAGE, "cat", f"files/street-{slot}.save", check=False))
             for slot in range(2)]
    return max(slots, key=lambda record: record.get("revision", -1))


def colour_boxes(image, colour=CORAL, tolerance=8):
    # Locate solid fills of one colour: buttons, map pins, app tiles.
    small = image.resize((image.width // 2, image.height // 2))
    pixels = small.load()
    available = {
        (x, y)
        for y in range(10, small.height - 6)
        for x in range(small.width)
        if all(abs(value - target) < tolerance for value, target in zip(pixels[x, y], colour))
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
    minimum_y = .70 if kind == "ticket" else .4
    found = [b for b in colour_boxes(img, colour)
             if b[3]-b[1] > img.width*minimum_width and b[4]-b[2] > 23 and b[2] > img.height*minimum_y]
    if found:
        _, x1, y1, x2, y2 = max(found)
        return (x1+x2)//2, (y1+y2)//2
    return None


def app_tile(colour, trim=None):
    """The centre of a home-screen app tile whose fill is this colour: a
    roughly square region around the tile's picture, unlike text or a wide
    button. Tiles are 64 units, 128 px on the 2x emulator screen. A tile's
    picture can split its fill into pieces, so pieces that touch the same
    tile are joined first."""
    img = screenshot()
    groups = []
    fills = colour_boxes(img, colour)
    if trim:
        fills += colour_boxes(img, trim)
    for area, x1, y1, x2, y2 in sorted(fills, reverse=True):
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


def device_clock():
    return int(adb("shell", "date", "+%s"))


def screens_since(since):
    """The screens the phone opened since a device time, from the debug build's log."""
    log = adb("logcat", "-d", "-v", "epoch", "-s", "godot:I", check=False).decode(errors="replace")
    return [m.group(2) for m in re.finditer(r"^\s*(\d+)\.\d+\s.*: screen (\w+)\s*$", log, re.M)
            if int(m.group(1)) >= since]


def open_app(colour, trim=None):
    """Touch a home-screen tile until the phone logs that its app opened. Right
    after a restart the launcher can show before it takes touches, and a frame
    without the tile doesn't mean the app opened."""
    target = APP_IDS[colour]
    since = device_clock()
    touches = 0

    def app_opened():
        nonlocal touches
        if target in screens_since(since):
            return True
        point = app_tile(colour, trim)
        if point:
            press_at(point)
            touches += 1
            time.sleep(1.2)
        return None

    app_opened.__name__ = "opening " + target
    wait_for(lambda: app_tile(colour, trim), 45)
    wait_for(app_opened, 45)
    if touches > 1:
        print(f"Opening {target} took {touches} touches.")


def map_pins(img):
    """Centres of solid coral map pins (about 30 px circles) in the map area."""
    return [((x1+x2)//2, (y1+y2)//2) for _, x1, y1, x2, y2 in colour_boxes(img)
            if 19 <= x2-x1 <= 49 and 19 <= y2-y1 <= 49 and img.height*.08 < y1 < img.height*.62]


def press_at(point):
    x, y = map(str, point)
    adb("shell", "input", "swipe", x, y, x, y, "300")


def act_until(label, check, kind="button", colour=CORAL, seconds=30):
    """Allow the software GPU to draw and receive a touch before retrying."""
    def action():
        saved = check()
        if saved:
            return saved
        point = locate_control(kind, colour)
        if point:
            press_at(point)
            time.sleep(1)
        return None

    action.__name__ = label
    return wait_for(action, seconds)


def install_fixture(folder):
    saves = (read_save(path.read_bytes()) for path in folder.glob("street-*.save"))
    fixture = max(saves, key=lambda record: record.get("revision", -1), default={})
    assert fixture, f"Missing fixture save in {folder}"
    adb("shell", "am", "force-stop", PACKAGE)
    fixture["revision"] = max(fixture["revision"], state().get("revision", -1)) + 1
    payload = json.dumps(fixture, separators=(",", ":"))
    envelope = json.dumps({"payload": payload, "hash": hashlib.sha256(payload.encode()).hexdigest()})
    subprocess.run(["adb", "shell", "-T", f"run-as {PACKAGE} sh -c 'cat > files/street-0.save'"],
                   input=envelope.encode(), check=True)
    assert state()["revision"] == fixture["revision"], "the fixture must be the newest valid save"
    launch()
    return fixture


def collect_ready(deal):
    open_app(MAPS_TILE)

    def collected():
        record = state()
        return record if record and all(row["uid"] != deal["uid"] for row in record["contracts"]) else None

    return act_until(f"collecting {deal['job']}", collected, "ticket", MINT, seconds=45)


def targets_button(img):
    for _, x1, y1, x2, y2 in colour_boxes(img, SURFACE):
        if (x1 > img.width * .55 and x2 > img.width * .9 and y2 < img.height * .20
                and x2 - x1 > img.width * .17 and y2 - y1 > 36):
            return (x1 + x2) // 2, (y1 + y2) // 2
    return None


def save_targets_screen(name):
    adb("shell", "input", "keyevent", "4")
    open_app(STASH_TILE)

    def stash_open():
        img = screenshot()
        point = targets_button(img)
        return (img, point) if point else None

    img, point = wait_for(stash_open)
    img.save(SCREEN_DIR / name.replace("targets", "stash"))

    def targets_open():
        press_at(point)
        time.sleep(1)
        img = screenshot()
        return img if targets_button(img) is None else None

    wait_for(targets_open).save(SCREEN_DIR / name)


def save_thread():
    # Lio is the starter contact. A successful tap marks his saved messages read.
    def thread_open():
        texts = [m for m in state().get("inbox", []) if m["contact"] == "lio"]
        if texts and all(m["read"] for m in texts):
            return True
        img = screenshot()
        # Contacts have nearby tinted backgrounds, so match Lio's fill closely.
        rows = [b for b in colour_boxes(img, LIO_UNREAD, tolerance=3)
                if b[3] - b[1] > img.width * .72 and b[4] - b[2] > 70]
        if rows:
            _, x1, y1, x2, y2 = min(rows, key=lambda row: row[2])
            press_at(((x1 + x2) // 2, (y1 + y2) // 2))
        return None

    wait_for(thread_open, 30)
    time.sleep(1)
    screenshot().save(SCREEN_DIR / "07A-messages-thread.png")
    adb("shell", "input", "keyevent", "4")


def save_app(name, colour, trim=None):
    open_app(colour, trim)
    wait_for(lambda: app_tile(MAPS_TILE) is None)
    screenshot().save(SCREEN_DIR / name)
    adb("shell", "input", "keyevent", "4")
    wait_for(lambda: app_tile(MAPS_TILE), 20)


def play_targets(folder):
    stock = install_fixture(folder / "stockpile")
    assert stock["stock"]["baggie"] == 4 and not stock["flags"].get("did:arcade_sale")
    assert len(stock["contracts"]) == 1 and stock["contracts"][0]["job"] == "pier_pickup"
    held = collect_ready(stock["contracts"][0])
    assert held["stock"]["baggie"] == 7 and held["flags"].get("target:sample_run")
    assert held["cash"] == stock["cash"] + 25 and not held["flags"].get("did:arcade_sale"), held
    print("Stock from Night Window and Tide Pier completed Stock the Shelves before the first sale.")
    save_targets_screen("08-targets-stockpile.png")

    sales = install_fixture(folder / "cross-buyer")
    first, second = sales["contracts"]
    assert (first["job"], second["job"]) == ("arcade_sale", "pier_counter_sale")
    partial = collect_ready(first)
    assert partial["cash"] == sales["cash"] + first["reward"]["cash"], partial
    assert [deal["uid"] for deal in partial["contracts"]] == [second["uid"]], partial
    assert partial["target_progress"]["across_bay"] == {"baggie": 17}, partial
    assert partial["target_progress"]["hotel_round"] == {"baggie": 11, "taffy": 6}, partial

    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    wait_for(lambda: app_tile(MAPS_TILE), 45)
    reopened = state()
    assert reopened["target_progress"] == partial["target_progress"] and reopened["cash"] == partial["cash"], reopened
    finished = collect_ready(second)
    assert not finished["contracts"] and finished["cash"] == partial["cash"] + second["reward"]["cash"] + 75 + 100, finished
    assert all(finished["flags"].get("target:" + name) for name in ("across_bay", "hotel_round")), finished
    assert finished["target_progress"]["big_table"] == {"baggie": 11, "taffy": 5}, finished
    print("Palm Arcade and Tide Pier advanced the same targets across a restart and paid both bonuses once.")
    save_targets_screen("09-targets-cross-buyer.png")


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
    # The opening: meet Lio, then run her sale with nothing of your own. Each
    # step's sheet has one coral button, and the map glides to the next stop.
    act_until("done:tut_meet", lambda: state().get("flags", {}).get("done:tut_meet"))
    act_until("Lio's sale", lambda: next((deal for deal in state().get("contracts") or [] if deal["job"] == "lio_catch_up"), None))
    begun = state()
    assert (begun["cash"], begun.get("stock", {}).get("baggie", 0), begun["rep"]) == (0, 0, 10), begun
    assert any(text["contact"] == "lio" for text in begun.get("inbox", [])), "Lio's texts are saved"
    screenshot().save(SCREEN_DIR / "03-lio-sale.png")
    wait_for(lambda: locate_control("ticket", MINT), 90)

    def lio_paid():
        record = state()
        return record if record and not record["contracts"] and record["cash"] == 30 else None

    paid_run = act_until("Lio's pay", lio_paid, "ticket", MINT)
    assert paid_run["rep"] == 18 and not paid_run.get("stock", {}).get("baggie"), paid_run
    print("Lio's sale paid $30 with nothing of the player's own.")
    # Tide Pier is suggested next: Lio's $30 pays for the first pickup up front.
    deal = act_until("the paid pickup", lambda: (state().get("contracts") or [None])[0])
    assert deal["job"] == "pier_pickup" and state()["cash"] == 0, deal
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
    assert final["cash"] == 0 and not final["contracts"] and final["rep"] == 21, final

    # Tap a pin on the map. Tide Pier is centred (now waiting for cash), and
    # Palm Arcade is the nearest coral pin to its left, ready for a sale. On
    # the big map it starts off screen to the left, so drag the map right, a
    # little at a time, until it comes into full view.
    dragged = []

    def arcade_pin():
        img = screenshot()
        left = [p for p in map_pins(img) if 40 < p[0] < img.width/2 - 40]
        if left:
            return max(left, key=lambda p: p[0])
        if len(dragged) < 4:
            # A slow drag, so the map doesn't fling past.
            y0 = int(img.height * .3)
            adb("shell", "input", "swipe", str(img.width//2 - 100), str(y0), str(img.width//2 + 100), str(y0), "1500")
            dragged.append(True)
            time.sleep(1.5)
        else:
            print("Coral pins on the map:", map_pins(img))
        return None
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

    # How smoothly things run: debug builds log the frame rate and the open
    # screen every 5 s. This emulator draws in software, so phones do better;
    # the home screen is there to compare with.
    time.sleep(11)
    log = adb("logcat", "-d", "-s", "godot:I", check=False).decode(errors="replace")
    for screen in ("home", "maps"):
        rates = [int(n) for n in re.findall(r"fps %s (\d+)" % screen, log)]
        print("Frames per second on the emulator (software GPU, 720 x 1600), %s:" % screen, rates[-4:])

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
    save_thread()
    adb("shell", "input", "keyevent", "4")
    wait_for(lambda: app_tile(MAPS_TILE), 20)
    save_app("10-estate.png", ESTATE_TILE)
    save_app("11-calendar.png", *CALENDAR_TILE)
    save_app("12-settings.png", SETTINGS_TILE)
    print("Android API", adb("shell", "getprop", "ro.build.version.sdk").decode().strip(),
          "passed the home screen, the starter offers, a paid pickup across process death, a pin tap,",
          "the offer drawer, the sale ticket, a map drag and Back to the home screen.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-fixtures", type=Path, help="Run the target scenarios on the disposable emulator")
    args = parser.parse_args()
    if args.target_fixtures and not adb("get-serialno").strip().startswith(b"emulator-"):
        parser.error("--target-fixtures needs a disposable Android emulator")
    main()
    if args.target_fixtures:
        play_targets(args.target_fixtures)
