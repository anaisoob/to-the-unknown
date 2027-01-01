#!/usr/bin/env python3
"""Makes fine_wood.png, the wheel's wood that gui-BLENDER_v249.blend reads from beside it and
that the gfx repository lacks, from Jana Weigel's (Janexx) wood1.png of her cannon foundry
(janexx/buildings/cannonfoundry/textures): its grain in the weathered grey-brown of the game's
600 px wheel (COLOUR: in the scene's light the rim then has the old wheel's colour).

    uv run --no-project --with pillow --with numpy python -I fine_wood.py WOOD1 OUT_DIR
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

src, out = sys.argv[1], Path(sys.argv[2])
COLOUR = np.array([0.376, 0.353, 0.312])
CONTRAST = 0.12
g = np.asarray(Image.open(src).convert('L'), dtype=float) / 255.0
g = (g - g.mean()) / (g.std() + 1e-6)
v = np.clip(COLOUR[None, None, :] * (1 + CONTRAST * g[..., None]), 0, 1)
Image.fromarray((v * 255).astype(np.uint8), 'RGB').save(out / 'fine_wood.png')
