extends Control
## The selected ship, when it is off the screen: an arrow at the screen's edge pointing to
## it, in the owner's colour (the port's own, user's wish 2026-11-22). Over the map, under
## the panels; clicks go through.

const MARGIN := 56.0
var main


func _init(view) -> void:
	main = view
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var ship = main.selected
	if ship == null or not ship.has("ticks") or ship.get("removed", false) or not main.sim.ships.has(ship):
		return
	var view := get_viewport_rect().size
	var world: Vector2 = main.to_screen(main.ships.ship_position(ship))
	var at: Vector2 = (world - main.camera.position) * main.camera.zoom + view / 2
	var inner := Rect2(Vector2.ONE * MARGIN, view - Vector2.ONE * MARGIN * 2)
	if Rect2(Vector2.ZERO, view).grow(-8).has_point(at):
		return  # on screen
	var centre := view / 2
	var dir := (at - centre).normalized()
	# where the line from the centre to the ship leaves the inner rectangle
	var t := INF
	if dir.x != 0:
		t = minf(t, ((inner.end.x if dir.x > 0 else inner.position.x) - centre.x) / dir.x)
	if dir.y != 0:
		t = minf(t, ((inner.end.y if dir.y > 0 else inner.position.y) - centre.y) / dir.y)
	var tip := centre + dir * t
	var side := Vector2(-dir.y, dir.x)
	var points := PackedVector2Array([tip + dir * 18, tip - dir * 6 + side * 13, tip - dir * 6 - side * 13])
	var colour: Color = main.owner_color(str(ship.get("owner", "player")))
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)
	draw_colored_polygon(points, Color(colour, pulse))
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), Color.BLACK, 2.0)
	draw_circle(tip - dir * 18, 7.0, Color(colour, pulse))
	draw_arc(tip - dir * 18, 7.0, 0, TAU, 20, Color.BLACK, 2.0)
