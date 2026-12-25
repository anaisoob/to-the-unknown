extends TextureRect
## A picture of the HUD that takes the clicks on its painted part (the minimap's ring, the
## glass under the main buttons), so that a click on it does not reach the map beneath; its
## transparent parts let them through (to the minimap in the ring, or the map).

var _image: Image


func _has_point(point: Vector2) -> bool:
	if texture == null or size.x <= 0 or size.y <= 0:
		return false
	if _image == null:
		_image = texture.get_image()
		if _image == null:
			return false
		if _image.is_compressed():
			_image.decompress()
	var p := Vector2i(point * Vector2(_image.get_size()) / size)
	if p.x < 0 or p.y < 0 or p.x >= _image.get_width() or p.y >= _image.get_height():
		return false
	return _image.get_pixelv(p).a > 0.5
