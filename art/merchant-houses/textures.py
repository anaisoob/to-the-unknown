# SPDX-License-Identifier: GPL-2.0-or-later
"""Fetch the Poly Haven textures (CC0) the Merchants' houses are rendered with.

python3 art/merchant-houses/textures.py
They go to art/merchant-houses/textures/ (not in git: fetched again when needed), 1k JPEGs,
colour and OpenGL normal map; each file is checked against Poly Haven's MD5.
"""

import hashlib
import json
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "textures"
# Poly Haven id -> author (all CC0); the real size is read from the API for the mapping
TEXTURES = {
    "red_brick_03": "Rob Tuytel",
    "medieval_red_brick": "Rob Tuytel",
    "plastered_wall_02": "Charlotte Baglioni",
    "plastered_stone_wall": "Rob Tuytel",
    "roof_slates_02": "Rob Tuytel",
    "clay_roof_tiles_02": "Amal Kumar",
    "medieval_wood": "Rob Tuytel",
    "old_sandstone_02": "Dimitrios Savva",
    "weathered_plank_siding": "Dimitrios Savva",
}
MAPS = {"Diffuse": "diff", "nor_gl": "nor"}
AGENT = {"User-Agent": "to-the-unknown-art-fetch"}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT)) as answer:
        return answer.read()


def main():
    OUT.mkdir(exist_ok=True)
    sizes = {}
    info = json.loads(get("https://api.polyhaven.com/assets?t=textures"))
    for name in TEXTURES:
        sizes[name] = info[name].get("dimensions", [2000, 2000])
        files = json.loads(get(f"https://api.polyhaven.com/files/{name}"))
        for key, short in MAPS.items():
            entry = files[key]["1k"]["jpg"]
            path = OUT / f"{name}_{short}.jpg"
            if path.exists() and hashlib.md5(path.read_bytes()).hexdigest() == entry["md5"]:
                continue
            data = get(entry["url"])
            if hashlib.md5(data).hexdigest() != entry["md5"]:
                raise SystemExit(f"{path.name}: checksum differs")
            path.write_bytes(data)
            print("fetched", path.name)
    (OUT / "sizes.json").write_text(json.dumps(sizes, indent=1))


if __name__ == "__main__":
    main()
