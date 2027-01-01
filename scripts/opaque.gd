extends RefCounted
## Where the atlas pages are opaque (gen/opaque.bin, tools/opaque_masks.py): which building or
## ship is under the mouse. Sprite2D.is_pixel_opaque reads the whole page back from the graphics
## card at the first question on it, and the picture froze for ~200 ms.

const PATH := "res://gen/opaque.bin"
const BLOCK := 4  # atlas pixels a side of one bit

static var _pages := {}  # page -> [bits, bytes a row, width, height], read when first asked
static var _file: FileAccess
static var _missing := false


## Whether the atlas page is opaque there (a pixel of the page); null: no masks (an old gen/).
static func at(page: int, pixel: Vector2):
	var m = _pages.get(page)
	if m == null:
		m = _read(page)
		if m == null:
			return null
	var x := int(pixel.x) / BLOCK
	var y := int(pixel.y) / BLOCK
	if x < 0 or y < 0 or x >= m[2] or y >= m[3]:
		return false
	return (m[0][y * m[1] + (x >> 3)] >> (x & 7)) & 1 == 1


static func _read(page: int):
	if _missing:
		return null
	if _file == null:
		_file = FileAccess.open(PATH, FileAccess.READ)
		if _file == null:
			_missing = true
			return null
	_file.seek(0)
	if page >= _file.get_32():
		return null
	_file.seek(4 + 16 * page)
	var start := _file.get_32()
	var length := _file.get_32()
	var width := _file.get_32()
	var height := _file.get_32()
	var row := (width + 7) / 8
	_file.seek(start)
	var bits := _file.get_buffer(length).decompress(row * height, FileAccess.COMPRESSION_DEFLATE)
	if bits.size() != row * height:
		_missing = true
		return null
	_pages[page] = [bits, row, width, height]
	return _pages[page]
