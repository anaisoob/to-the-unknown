extends MeshInstance2D
## Deeper water away from the islands: port of our FIFE fork's horizons/world/depthshading.py.
## The open sea is one repeated image; a translucent dark blue is laid over it, nothing next
## to the islands (their shallow ring stays as it is), darker over DEPTH_CELLS cells towards
## the open sea. One mesh with an alpha at every cell corner, blended smoothly by the
## graphics card; neighbouring cells share their corners, so there are no seams.
## View only: nothing of it is saved or used by the simulation.

const DEPTH_CELLS := 14                  # cells from the coast to the darkest water
const MAX_ALPHA := 0.42                  # darkness of the open sea
const COLOUR := Color8(6, 28, 58)        # deep navy laid over the water

var main  # the view (to_screen of the current rotation)
var x0 := 0
var y0 := 0
var width := 0
var height := 0
var alphas := PackedFloat32Array()       # (width + 1) x (height + 1) corners, row by row


## The cells under the sea images and the alpha of their corners.
func setup(view, land: Dictionary, sea_blocks: Array) -> void:
	main = view
	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -(1 << 30)
	var max_y := -(1 << 30)
	for a in sea_blocks:  # a block covers (x + 1 .. x + 10, y - 9 .. y) of its anchor
		min_x = mini(min_x, int(a[0]) + 1)
		min_y = mini(min_y, int(a[1]) - 9)
		max_x = maxi(max_x, int(a[0]) + 11)
		max_y = maxi(max_y, int(a[1]) + 1)
	x0 = min_x
	y0 = min_y
	width = max_x - min_x
	height = max_y - min_y
	var dist := _distance_to_land(land)
	var cell := {}
	var at := func(x: int, y: int) -> float:
		var key := Vector2i(x, y)
		if not cell.has(key):
			cell[key] = _darkness(dist.get(key, -1))
		return cell[key]
	alphas.resize((width + 1) * (height + 1))
	var k := 0
	for j in height + 1:
		var cy := y0 + j
		for i in width + 1:
			var cx := x0 + i
			# corner (i, j) lies between the cells (cx - 1, cy - 1) and (cx, cy)
			var mean: float = (at.call(cx - 1, cy - 1) + at.call(cx, cy - 1) + at.call(cx - 1, cy)
					+ at.call(cx, cy)) / 4.0
			alphas[k] = mean * MAX_ALPHA
			k += 1
	rebuild()


## Chebyshev distance of the cells to the nearest land cell, up to DEPTH_CELLS + 1.
func _distance_to_land(land: Dictionary) -> Dictionary:
	var dist := {}
	var queue: Array[Vector2i] = []
	for p in land:
		dist[p] = 0
		queue.append(p)
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var d: int = dist[p] + 1
		if d > DEPTH_CELLS + 1:
			continue
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var n := p + Vector2i(dx, dy)
				if not dist.has(n) and n.x >= x0 - 1 and n.x <= x0 + width and n.y >= y0 - 1 and n.y <= y0 + height:
					dist[n] = d
					queue.append(n)
	return dist


## Darkness 0..1 of a cell at this distance from land (-1: far away).
static func _darkness(distance: int) -> float:
	if distance < 0:
		return 1.0
	var t := clampf(float(distance - 1) / (DEPTH_CELLS - 1), 0.0, 1.0)
	return t * t * (3 - 2 * t)  # smoothstep


var _meshes := {}  # view rotation -> its mesh, made once


## The mesh for the current view rotation (cell corners go through to_screen).
func rebuild() -> void:
	if not _meshes.has(main.view_rot):
		_meshes[main.view_rot] = _make_mesh()
	mesh = _meshes[main.view_rot]


## Makes another view rotation's mesh ahead of time (main.prepare_turns).
func prepare(rot: int) -> void:
	if _meshes.has(rot):
		return
	var keep: int = main.view_rot
	main.view_rot = rot
	_meshes[rot] = _make_mesh()
	main.view_rot = keep


func _make_mesh() -> ArrayMesh:
	var verts := PackedVector2Array()
	var colors := PackedColorArray()
	verts.resize((width + 1) * (height + 1))
	colors.resize(verts.size())
	var k := 0
	for j in height + 1:
		for i in width + 1:
			# a cell (x, y) spans x - 0.5 .. x + 0.5 around its centre
			verts[k] = main.to_screen(Vector2(x0 + i - 0.5, y0 + j - 0.5))
			colors[k] = Color(COLOUR, alphas[k])
			k += 1
	var indices := PackedInt32Array()
	for j in height:
		for i in width:
			var a := j * (width + 1) + i
			var b := a + 1
			var c := a + width + 1
			var d := c + 1
			indices.append_array([a, b, d, a, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
