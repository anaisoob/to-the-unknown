# SPDX-License-Identifier: GPL-2.0-or-later
"""Food (005): a dark glazed clay bowl of stew with a wooden spoon. One plain shape that reads
as a meal at 32 px; the old icon, a raw steak, was mistaken for meat (151). Unknown Horizons
has no such model: the bowl is turned and modelled anew with the helpers of
art/resource-icons/render.py (same camera, light and look as the icons made there).

    blender -b --factory-startup --python food_bowl.py -- [--out DIR]
"""

import argparse
import importlib.util
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("icon_render", HERE.parent / "resource-icons/render.py")
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)

# radius, height: foot, outer wall, rim, inner wall, bottom
BOWL = [(.30, 0), (.50, .04), (.70, .22), (.80, .44), (.82, .50), (.76, .50),
        (.70, .30), (.50, .14), (.20, .10)]


def bowl():
    clay = r.surface("Dark glazed clay bowl", (.17, .075, .03), (.34, .16, .06), (20, 20, 20),
                     roughness=.45, bump=.05)
    stew = r.finish("Thick golden stew", (.85, .45, .10), .55, grain=20)
    r.vessel("Bowl", BOWL, (0, 0, 0), clay, 48)
    r.vessel("Stew", [(.74, .42), (.55, .45), (.0, .46)], (0, 0, 0), stew, 48)
    potato = r.finish("Potato pieces", (.92, .74, .30), .7, grain=15)
    carrot = r.finish("Carrot pieces", (.95, .36, .05), .6, grain=15)
    for i, (x, y, mat) in enumerate([(-.30, .18, potato), (.10, .34, carrot), (.32, .02, potato),
                                      (-.08, -.04, carrot), (-.18, -.34, potato), (.22, -.30, carrot)]):
        r.rounded("Chunk", (x, y, .47), (.14, .13, .08), mat, angle=37 * i)
    spoon = r.finish("Wooden spoon", (.62, .40, .17), .7, grain=40)
    # the spoon rests in the stew, its handle over the rim to the upper right
    r.rounded("Spoon bowl", (.15, .12, .48), (.16, .11, .05), spoon, angle=45)
    r.rod("Spoon handle", (.25, .22, .49), (.62, .58, 1.12), .05, spoon)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=HERE / "selected")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.out.mkdir(parents=True, exist_ok=True)
    r.render("005", bowl, args.out.resolve())


if __name__ == "__main__":
    main()
