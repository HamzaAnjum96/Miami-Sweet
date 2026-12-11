"""Play the normal touch UI on an installed debug APK and check saved outcomes."""
import hashlib
import io
import json
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from collections import deque
from pathlib import Path

from PIL import Image

PACKAGE = "games.miamisweet.streetjobs"
SCREEN_DIR = Path("build/screens")
CORAL = (255, 159, 137)
MINT = (133, 230, 205)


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
    screenshot().save(SCREEN_DIR / "last-screen.png")
    raise RuntimeError("Timed out waiting for " + check.__name__)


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
    # Locate the solid fill of the rendered primary action or selected marker.
    small = image.resize((image.width // 2, image.height // 2))
    pixels = small.load()
    available = {
        (x, y)
        for y in range(20, small.height - 10)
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


def locate_control(kind, colour=CORAL, marker_x=None):
    img = screenshot()
    boxes = colour_boxes(img, colour)
    if kind == "button":
        found = [b for b in boxes if b[3]-b[1] > img.width*.55 and b[4]-b[2] > 23 and b[2] > img.height*.49]
    else:
        found = [b for b in boxes if 19 <= b[3]-b[1] <= 49 and 19 <= b[4]-b[2] <= 49 and
                 img.height*.12 < b[2] < img.height*.75 and abs((b[1]+b[3])*.5/img.width-marker_x) < .045]
    if found:
        _, x1, y1, x2, y2 = max(found)
        return (x1+x2)//2, (y1+y2)//2
    return None

def tap_control(kind, colour=CORAL, marker_x=None):
    def locate():
        return locate_control(kind, colour, marker_x)
    x, y = wait_for(locate)
    adb("shell", "input", "tap", str(x), str(y))
    time.sleep(.35)


def main():
    SCREEN_DIR.mkdir(parents=True, exist_ok=True)
    adb("shell", "settings", "put", "secure", "immersive_mode_confirmations", "confirmed")
    launch()
    time.sleep(2)
    dismiss_fullscreen_hint()
    wait_for(lambda: locate_control("button"), 45)
    screenshot().save(SCREEN_DIR / "01-map.png")
    for step in range(1, 4):
        if step > 1:
            tap_control("marker", marker_x=.56 if step == 2 else .79)
        tap_control("button")
        wait_for(lambda: state().get("tutorial") == step)
    result = state()
    assert (result["cash"], result["baggies"], result["jobs_done"]) == (45, 0, 1), result
    screenshot().save(SCREEN_DIR / "02-first-sale.png")
    tap_control("button")  # View a pickup
    tap_control("button")  # Start pickup
    active = wait_for(lambda: state().get("active"))
    assert active["id"] == "pickup", active
    adb("shell", "am", "force-stop", PACKAGE)
    remaining = active["due"] - int(adb("shell", "date", "+%s"))
    time.sleep(max(0, remaining)+1)
    launch()
    wait_for(lambda: locate_control("button", MINT), 45)
    screenshot().save(SCREEN_DIR / "03-ready-to-collect.png")
    tap_control("button", MINT)
    final = wait_for(lambda: state() if state().get("cash") == 57 else None)
    assert final["baggies"] == 2 and final["jobs_done"] == 2 and not final["active"], final
    img = screenshot()
    adb("shell","input","tap",str(int(img.width*.76)),str(int(img.height*.95)))
    wait_for(lambda: not locate_control("button"))
    screenshot().save(SCREEN_DIR / "04-inventory.png")
    print("Android API", adb("shell","getprop","ro.build.version.sdk").decode().strip(),
          "passed first sale, timed pickup across process death and collection. Wallet $57, two baggies.")


if __name__ == "__main__":
    main()
