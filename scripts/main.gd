extends Node2D
## Будує світ із текстової карти. Хочеш малювати мишкою — створи TileMapLayer у редакторі
## з тим самим TileSet і прибери build_map().

const MAP := [
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
	"WT..,....TT.........~~~~~.......,...TTTW",
	"W....S.......,.....~~~~~~~.....S.....TTW",
	"W..TT..............~~~~~~~...........,.W",
	"W..TT.....,.........~~~~~.....TT.......W",
	"W..........######...........,.TT...S...W",
	"W....,.....#....#......................W",
	"W..........#.N..#####################..W",
	"W.....P....#....#.................,.#..W",
	"W..........######..TT...............#..W",
	"W...........#......TT....S..........#..W",
	"W.,.........#.......................#..W",
	"W...TT......#...,.....~~~...........#..W",
	"W...TT......#........~~~~~....TT....#..W",
	"W...........#.........~~~.....TT....#..W",
	"W.....S.....#.......................#..W",
	"W...........###########################W",
	"W..,.....TT......................S.....W",
	"WTT......TT...,......TTT...............W",
	"WTTT................TTTTT.........,..TTW",
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
]
# символ карти -> номер тайла в assets/tiles.png
const TILES := {".": 0, ",": 1, "#": 2, "~": 3, "T": 4, "W": 5}
const SOLID := [3, 4, 5]
const TILE := 32  # розмір тайла в пікселях  # вода, дерево, стіна — крізь них не пройти

var player_scene: PackedScene = load("res://scenes/player.tscn")
var slime_scene: PackedScene = load("res://scenes/slime.tscn")
var npc_scene: PackedScene = load("res://scenes/npc.tscn")

func _ready() -> void:
	randomize()
	build_map()

func build_map() -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = _make_tileset()
	layer.z_index = -1
	add_child(layer)

	var entities := Node2D.new()
	entities.y_sort_enabled = true  # хто нижче на екрані — малюється поверх
	add_child(entities)

	for y in MAP.size():
		var row: String = MAP[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			if TILES.has(ch):
				layer.set_cell(cell, 0, Vector2i(TILES[ch], 0))
				continue
			layer.set_cell(cell, 0, Vector2i(0, 0))  # під персонажем — трава
			var node: Node2D = null
			match ch:
				"P": node = player_scene.instantiate()
				"S": node = slime_scene.instantiate()
				"N": node = npc_scene.instantiate()
			if node:
				node.position = Vector2(x * TILE + TILE / 2, y * TILE + TILE / 2)
				entities.add_child(node)

	# камера не виходить за краї карти
	var cam: Camera2D = get_tree().get_first_node_in_group("player").get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP[0].length() * TILE
	cam.limit_bottom = MAP.size() * TILE

func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/tiles.png")
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for i in 6:
		src.create_tile(Vector2i(i, 0))
	for i in SOLID:
		var td := src.get_tile_data(Vector2i(i, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)]))
	return ts
