#!/usr/bin/env python3
"""Draws mainmenu_button_bg.png, the brass ring with a pale glass under each button of the
wheel, anew at four times the size of the game's (103x100, no original found): its thin brass
rim, the cream glass with a gloss at the top and a glow at the bottom, the soft shadow below.

    uv run --no-project --with pillow --with numpy python -I button_ring.py mainmenu_button_bg.png
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

W, H = 412, 400
CX, CY, R = 204.0, 198.0, 146.0   # the old one: (51, 49.5), 36.5
RIM = 11.0
y, x = np.mgrid[0:H, 0:W].astype(float) + 0.5
dx, dy = x - CX, y - CY
d = np.hypot(dx, dy)
img = np.zeros((H, W, 4))

# the shadow: a blurred disc a little below
shadow = Image.fromarray(((d < R + 2) * 150).astype(np.uint8), 'L').filter(ImageFilter.GaussianBlur(12))
s = np.roll(np.asarray(shadow, dtype=float) / 255.0, 10, axis=0)
img[..., 3] = s

def over(rgb, a):
	global img
	a = a[..., None]
	out_a = a + img[..., 3:4] * (1 - a)
	img[..., :3] = (rgb * a + img[..., :3] * img[..., 3:4] * (1 - a)) / np.maximum(out_a, 1e-6)
	img[..., 3:4] = out_a

def cover(r, soft=1.0):
	return np.clip(r - d + 0.5 * soft, 0, soft) / soft

# the glass: cream, darker at the top, a glow at the bottom
t = np.clip((dy / R + 1) / 2, 0, 1)[..., None]
glass = np.array([208, 200, 184]) * (1 - t) + np.array([234, 230, 218]) * t
glow = np.exp(-((dx / (R * 0.55)) ** 2 + ((dy - R * 0.45) / (R * 0.35)) ** 2))[..., None]
glass = glass * (1 - 0.5 * glow) + np.array([245, 243, 235]) * 0.5 * glow
over(glass / 255.0, cover(R - RIM + 1) * 0.88)
# the gloss: a lighter crescent in the upper half
gloss = cover(R - RIM - 6) * np.clip(1 - np.hypot(dx / (R * 0.85), (dy + R * 0.45) / (R * 0.55)), 0, 1) ** 0.6
gloss *= (dy < R * 0.05)
over(np.ones((H, W, 3)) * np.array([1.0, 0.99, 0.96]), gloss * 0.35)
# the brass rim: light at the top left, dark at the bottom right, with a dark inner line
ang = (dx * -0.7 + dy * -0.7) / np.maximum(d, 1)
brass = np.array([250, 222, 148]) * ((ang + 1) / 2)[..., None] + np.array([150, 112, 48]) * ((1 - ang) / 2)[..., None]
band = np.abs(d - (R - RIM / 2)) / (RIM / 2)
brass = brass * (1 - 0.25 * band[..., None] ** 2)
rim = cover(R) * (1 - cover(R - RIM))
over(brass / 255.0, rim)
inner = np.clip(1 - np.abs(d - (R - RIM)) / 1.6, 0, 1)
over(np.zeros((H, W, 3)) + np.array([0.35, 0.27, 0.12]), inner * 0.7)
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), 'RGBA').save(sys.argv[1])
