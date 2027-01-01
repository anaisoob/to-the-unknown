extends RefCounted
## The unexplored map's old paper for the small maps (the minimap, the trade route window's map,
## the new game window's preview): a yellowed colour with irregular stains of three sizes (smooth
## noise, no lines), the same every time; each size is made once.

const COLOUR := Color8(196, 170, 122)  # not seen yet
const RIM := Color8(112, 80, 48)       # its edge towards the seen part, as if burnt

static var _papers := {}  # size -> Image


static func image(size: Vector2i) -> Image:
	if _papers.has(size):
		return _papers[size]
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	noise.frequency = 0.12
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var grey := noise.get_image(size.x, size.y, false, false, true)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, COLOUR.darkened(0.08 + 0.22 * (grey.get_pixel(x, y).r - 0.5)))
	_papers[size] = img
	return img
