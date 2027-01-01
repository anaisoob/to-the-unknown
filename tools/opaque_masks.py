#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""gen/opaque.bin: where the atlas pages are opaque, one bit for every 4x4 pixels.

Which building or ship is under the mouse goes by the picture's opaque pixels. Asking the
texture reads the whole page back from the graphics card, ~200 ms for the first question on
each page: the picture froze when the mouse came over a ship or a building was clicked. The
game asks these masks instead (scripts/opaque.gd).

Written by convert_uh.py; for a gen/ made before: tools/opaque_masks.py [gen/]
(needs Pillow). Format, little endian: the number of pages, then for each page offset, length
(deflated), width and height in blocks (uint32), then the masks: rows of width bits, each row
padded to whole bytes, the first block in the lowest bit.
"""

import struct
import sys
import zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

BLOCK = 4
OPAQUE = 64  # a block's mean alpha from here on counts as the picture
REVERSED = bytes(int(f'{i:08b}'[::-1], 2) for i in range(256))


def mask(image):
	"""(deflated bits, width, height) of one page."""
	width, height = -(-image.width // BLOCK), -(-image.height // BLOCK)
	alpha = image.getchannel('A').resize((width, height), Image.BOX)
	bits = alpha.point(lambda a: 255 if a >= OPAQUE else 0).convert('1', dither=Image.Dither.NONE)
	return zlib.compress(bits.tobytes().translate(REVERSED), 9), width, height


def write(out, pages):
	with ThreadPoolExecutor(4) as pool:
		masks = list(pool.map(lambda p: mask(Image.open(p)), pages))
	at = 4 + 16 * len(masks)
	head = struct.pack('<I', len(masks))
	for data, width, height in masks:
		head += struct.pack('<4I', at, len(data), width, height)
		at += len(data)
	out.write_bytes(head + b''.join(m[0] for m in masks))


def write_masks(gen):
	pages = sorted(gen.glob('atlas_*.png'), key=lambda p: int(p.stem.split('_')[1]))
	assert [int(p.stem.split('_')[1]) for p in pages] == list(range(len(pages)))
	write(gen / 'opaque.bin', pages)


if __name__ == '__main__':
	write_masks(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / 'gen')
