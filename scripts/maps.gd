extends RefCounted
## Where the maps are (SavegameManager.get_maps): the game's in gen/maps/<name>.json, the
## player's own (made with the map editor) in user://maps/<name>.json, with the id
## "user:<name>"; random ones ("random:...") are made by randommap.gd. All have the same form:
## {"map", "ground" [[x, y, ground id, tile key, rotation]], "sea", "bounds"}.

const USER_DIR := "user://maps"        # PATHS.USER_MAPS_DIR
const USER_PREFIX := "user:"
const MAP_PADDING := 10                # MAP.PADDING
const MAP_BORDER := 30                 # MAP.BORDER
const WATER_TILE := 10                 # the open sea: one image per 10 x 10 tiles


static func is_user_map(id: String) -> bool:
	return id.begins_with(USER_PREFIX)


## The name shown in the lists.
static func title(id: String) -> String:
	return id.trim_prefix(USER_PREFIX)


static func user_id(name: String) -> String:
	return USER_PREFIX + name


static func path_of(id: String) -> String:
	# the id comes from saved games too (another player's): no way out of the folders
	if is_user_map(id):
		return USER_DIR.path_join(title(id).validate_filename() + ".json")
	return "res://gen/maps/%s.json" % id.validate_filename()


## The map, or {} when there is none of that id.
static func read(id: String, ground_sets: Dictionary) -> Dictionary:
	if id.begins_with("random:"):
		return preload("res://scripts/randommap.gd").make(id, ground_sets)
	var path := path_of(id)
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary and d.has("ground") else {}


## The player's maps by name, as the game's list has them: {"name" (the id), "players", "islands", "hidden"}.
static func user_maps() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(USER_DIR):
		return out
	var files := Array(DirAccess.get_files_at(USER_DIR)).filter(func(f): return f.ends_with(".json"))
	files.sort()
	for f in files:
		out.append({"name": user_id(f.get_basename()), "players": "", "islands": 0, "hidden": false})
	return out


static func exists(name: String) -> bool:
	return FileAccess.file_exists(path_of(user_id(name)))


## The open sea around the bounds (World.load_raw_map's fake tiles).
static func sea_blocks(bounds: Array) -> Array:
	var sea := []
	for x in range(int(bounds[0]) - MAP_BORDER, int(bounds[2]) + MAP_BORDER, WATER_TILE):
		for y in range(int(bounds[1]) - MAP_BORDER, int(bounds[3]) + MAP_BORDER, WATER_TILE):
			sea.append([x - 1, y + WATER_TILE - 1])
	return sea


## EditorCreateMapWidget: an empty map of size x size tiles (no islands, map_padding = size / 2).
static func empty(size: int) -> Dictionary:
	var half := size / 2
	var bounds := [-half, -half, half, half]
	return {"map": "new:%d" % size, "ground": [], "sea": sea_blocks(bounds), "bounds": bounds}


## A map from its ground (WorldEditor.save_map): the bounds are the land's and MAP.PADDING
## (as the converter makes them of the game's maps).
static func from_ground(id: String, ground: Array) -> Dictionary:
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for g in ground:
		lo = Vector2i(mini(lo.x, int(g[0])), mini(lo.y, int(g[1])))
		hi = Vector2i(maxi(hi.x, int(g[0]) + 1), maxi(hi.y, int(g[1]) + 1))
	if ground.is_empty():
		lo = Vector2i.ZERO
		hi = Vector2i.ZERO
	var bounds := [lo.x - MAP_PADDING, lo.y - MAP_PADDING, hi.x + MAP_PADDING, hi.y + MAP_PADDING]
	return {"map": id, "ground": ground, "sea": sea_blocks(bounds), "bounds": bounds}


## Written beside the old one, which goes only when everything is written.
static func write(name: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var path := path_of(user_id(name))
	var part := path + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "", false))
	var ok := f.get_error() == OK
	f.close()
	if not ok or DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		return false
	return true


## The tile set of a ground at a place (convert_uh.py read_map, randommap.gd make): the HD
## grass (3) and grass-to-sand (4) by the coordinates, the other grounds have one set each.
static func tile_key(gid: int, action: String, rotation: int, p: Vector2i, ground_sets: Dictionary) -> String:
	var set_id: String
	if gid == 3:
		set_id = "ts_habitat%d" % (posmod(p.x, 12) * 12 + posmod(p.y, 12))
	elif gid == 4:
		set_id = "ts_habitatcoast%d_r%d" % [posmod(p.x, 12) * 12 + posmod(p.y, 12), rotation]
	else:
		set_id = str(ground_sets[str(gid)])
	return "%s+%s" % [set_id, action]
