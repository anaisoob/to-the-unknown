extends RefCounted
## horizons/util/shapes/distances.py for Rect2i (right and bottom inclusive in UH: the last
## tile, here position + size - 1).


static func rect_right(r: Rect2i) -> int:
	return r.position.x + r.size.x - 1


static func rect_bottom(r: Rect2i) -> int:
	return r.position.y + r.size.y - 1


static func distance_rect_rect_sq(a: Rect2i, b: Rect2i) -> int:
	var dx := maxi(0, maxi(a.position.x - rect_right(b), b.position.x - rect_right(a)))
	var dy := maxi(0, maxi(a.position.y - rect_bottom(b), b.position.y - rect_bottom(a)))
	return dx * dx + dy * dy


static func distance_rect_rect(a: Rect2i, b: Rect2i) -> float:
	return sqrt(distance_rect_rect_sq(a, b))


static func distance_rect_tuple(r: Rect2i, p: Vector2) -> float:
	return distance_rect_xy(r, p.x, p.y)


static func distance_rect_xy(r: Rect2i, x: float, y: float) -> float:
	var dx := maxf(0.0, maxf(r.position.x - x, x - rect_right(r)))
	var dy := maxf(0.0, maxf(r.position.y - y, y - rect_bottom(r)))
	return sqrt(dx * dx + dy * dy)


static func cells(r: Rect2i) -> Array:
	var out := []
	for dx in r.size.x:
		for dy in r.size.y:
			out.append(r.position + Vector2i(dx, dy))
	return out


## Rect.__lt__: by left, then top (as Vector2i sorts).
static func sort_rects(list: Array) -> void:
	list.sort_custom(func(a, b): return a.position < b.position or (a.position == b.position and a.size < b.size))
