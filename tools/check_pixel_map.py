"""Regenerate the map and compare decoded pixels without altering the project."""

import argparse
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MAP_FILES = ("miami.png", "miami_overview.png", "miami_ripples.png")


def matches(filename, generated, checked_in):
    try:
        with Image.open(generated / filename) as actual, Image.open(checked_in / filename) as expected:
            if actual.size != expected.size:
                print(f"{filename}: regenerated size {actual.size}, checked-in size {expected.size}")
                return False
            pixels = np.asarray(actual.convert("RGBA"))
            reference = np.asarray(expected.convert("RGBA"))
            count = np.count_nonzero(np.any(pixels != reference, axis=-1))
    except OSError as error:
        print(f"{filename}: {error}")
        return False

    print(f"{filename}: {count:,} differing pixels")
    return count == 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets-dir", type=Path, default=ROOT / "assets/map",
                        help="compare against an alternate directory of map images")
    args = parser.parse_args()
    with TemporaryDirectory(prefix="miami-map-") as work_dir:
        staging = Path(work_dir)
        subprocess.run(
            ["godot", "--headless", "--script", "res://tools/export_city.gd", "--",
             str(staging / "build/city.json")],
            cwd=ROOT,
            check=True,
        )
        subprocess.run([sys.executable, ROOT / "tools/pixel_map.py"], cwd=staging, check=True)
        checks = [
            matches(name, staging / "assets/map", args.assets_dir) for name in MAP_FILES
        ]
    return 0 if all(checks) else 1


if __name__ == "__main__":
    sys.exit(main())
