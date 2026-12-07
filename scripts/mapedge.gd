extends Node2D
## The edge of the sea ships may sail on. The fork draws MAP.BORDER (30) more tiles of sea
## round MAP.PADDING, only so that the view never looks into the black void; they looked like
## the rest of the sea, and a click there was refused ("Your crew refuses to leave this map").
## The port darkens them, softly over the first FADE tiles: where the sea darkens, ships
## cannot go. View only.

const FADE := 3.0                         # tiles from the edge to the full darkness
const OUTER := 60.0                       # tiles beyond the edge (past MAP.BORDER)

var main
var style := "dark"                       # dark, haze, line (the trial's variants)
var strength := 0.3                       # the darkness beyond the fade


## variant: dark, haze or line, with :alpha for dark and haze (dark:0.3).
func _init(view, variant := "dark") -> void:
	main = view
	var parts := variant.split(":")
	style = parts[0]
	strength = float(parts[1]) if parts.size() > 1 else (0.3 if style == "dark" else 0.5)
	z_index = -2  # over the sea and its depth shading; no island reaches past the edge


func _draw() -> void:
	var b: Array = main.world.bounds
	var inner := Rect2(float(b[0]) - 0.5, float(b[1]) - 0.5, float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	if style == "line":
		var c := _corners(inner)
		c.append(c[0])
		draw_polyline(c, Color(0.93, 0.89, 0.8, 0.55), 3.0, true)
		return
	var colour := Color8(4, 14, 30) if style == "dark" else Color8(196, 210, 222)
	var alpha := strength
	_ring(inner, inner.grow(FADE), Color(colour, 0.0), Color(colour, alpha))
	_ring(inner.grow(FADE), inner.grow(OUTER), Color(colour, alpha), Color(colour, alpha))


## The four corners of a rectangle of the map, on the screen.
func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([main.to_screen(r.position), main.to_screen(Vector2(r.end.x, r.position.y)),
			main.to_screen(r.end), main.to_screen(Vector2(r.position.x, r.end.y))])


## The band between two rectangles, the inner side in one colour, the outer in the other
## (four trapezoids; the graphics card blends the colours between them).
func _ring(a: Rect2, b: Rect2, ca: Color, cb: Color) -> void:
	var i := _corners(a)
	var o := _corners(b)
	for k in 4:
		var n := (k + 1) % 4
		draw_polygon(PackedVector2Array([i[k], i[n], o[n], o[k]]), PackedColorArray([ca, ca, cb, cb]))
