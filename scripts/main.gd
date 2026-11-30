extends Node2D
## Будує світ: землю з тайлів, будинок з терасою, машину, ставок, дерева, стежки, NPC і ворогів.
## Координати — у пікселях. Тайл = 32 px. Карта 80 x 50 тайлів.

const TILE := 32
const MAP_W := 80
const MAP_H := 50

# номери тайлів в assets/ground.png
const T_GRASS := [0, 1, 2, 3]
const T_FLOWERS := [4, 5]
const T_COBBLE := [6, 7]
const T_PAVER := 8
const T_DIRT := 9

const HOUSE_BASE := Vector2(1280, 520)    # низ стіни будинку, середина
const POND_CENTER := Vector2(640, 1200)
const CAR_POS := Vector2(1540, 610)
const PLAYER_START := Vector2(1280, 660)
const NPC_POS := Vector2(1176, 690)
const DOG_POS := Vector2(1380, 700)
const BABA_POS := Vector2(992, 690)  # Баба Галя біля хвіртки городу
# нори мишей біля городу
const MOUSE_HOLES := [Vector2(700, 430), Vector2(1094, 520), Vector2(780, 724)]
const MAX_MICE := 3
const SNOWMEN := [Vector2(1100, 760), Vector2(860, 1060), Vector2(1700, 820)]
const XMAS_TREE := Vector2(1450, 470)

var player_scene: PackedScene = load("res://scenes/player.tscn")
const MOUSE := preload("res://scripts/mouse.gd")
var mouse_timer := 20.0
var npc_scene: PackedScene = load("res://scenes/npc.tscn")
var dog_scene: PackedScene = load("res://scenes/dog.tscn")
var baba_scene: PackedScene = load("res://scenes/baba.tscn")
var daylight := CanvasModulate.new()
var flakes: CPUParticles2D

var rng := RandomNumberGenerator.new()
var tiles: TileMapLayer
var ground: Node2D     # плоскі речі на землі (тераса, ставок, квіти)
var entities: Node2D   # усе, що сортується по висоті (Y-sort)
var blocked: Array[Rect2] = []  # де не садити дерева

func _ready() -> void:
	rng.seed = 2026  # світ однаковий при кожному запуску
	tiles = TileMapLayer.new()
	tiles.tile_set = _make_tileset()
	tiles.z_index = -2
	add_child(tiles)
	ground = Node2D.new()
	ground.z_index = -1
	add_child(ground)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)

	_paint_ground()
	_build_house()
	_build_pond()
	_build_farm()
	_add_prop("res://assets/car.png", CAR_POS, 78, Vector2(150, 22))
	_build_nature()
	_build_borders()
	_spawn_characters()
	add_child(daylight)
	_build_winter()
	add_to_group("world")
	Game.playing = true
	Game.play_music()  # після стріму/поїздки музика знову грає
	if not Game.pending_world.is_empty():
		load_state(Game.pending_world)
		Game.pending_world = {}
		Game.show_toast(Game.return_note if Game.return_note != "" else "Прогрес завантажено. День %d" % Game.day)
		Game.return_note = ""

# ---------------------------------------------------------------- збереження світу
var autosave_timer := 10.0

func save_state() -> Dictionary:
	var hero = get_tree().get_first_node_in_group("player")
	var dog = get_tree().get_first_node_in_group("dog")
	var farm = get_tree().get_first_node_in_group("farm")
	var npcs := {}
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			npcs["grouch_done"] = n.quest_done
		elif n.get("npc_name") == "Баба Галя":
			npcs["baba_met"] = n.met
	var dog_pos: Vector2 = hero.global_position if dog.carried else dog.global_position
	return {
		"player": [hero.global_position.x, hero.global_position.y], "hp": hero.hp,
		"dog": [dog_pos.x, dog_pos.y],
		"farm": farm.save_state(), "npcs": npcs,
	}

func load_state(w: Dictionary) -> void:
	var hero = get_tree().get_first_node_in_group("player")
	var dog = get_tree().get_first_node_in_group("dog")
	var farm = get_tree().get_first_node_in_group("farm")
	if w.has("player"):
		hero.global_position = Vector2(w["player"][0], w["player"][1])
		hero.get_node("Camera2D").reset_smoothing()
	if w.has("hp"):
		hero.hp = int(w["hp"])
		Game.hp_changed.emit(hero.hp, hero.max_hp)
	if w.has("dog"):
		dog.global_position = Vector2(w["dog"][0], w["dog"][1])
	if w.has("farm"):
		farm.load_state(w["farm"])
	var npcs: Dictionary = w.get("npcs", {})
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			n.quest_done = npcs.get("grouch_done", false)
		elif n.get("npc_name") == "Баба Галя":
			n.met = npcs.get("baba_met", false)
	Game.inventory_changed.emit()
	Game.gold_changed.emit(Game.gold)
	Game.fish_changed.emit(Game.fish_count, Game.fish_value)

# ---------------------------------------------------------------- поверхня під ногами (для звуку кроків)
func surface_at(pos: Vector2) -> String:
	var terrace := Rect2(HOUSE_BASE.x - 144, HOUSE_BASE.y, 288, 80)
	if terrace.has_point(pos):
		return "wood"
	var cell := Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))
	var t := tiles.get_cell_atlas_coords(cell).x
	if t in T_COBBLE or t == T_PAVER:
		return "stone"
	return "snow"

# ---------------------------------------------------------------- день і ніч
# ---------------------------------------------------------------- доставка посилок
const PARCEL_SPOT := Vector2(1280, 628)   # перед сходами тераси
const PARCEL_COLS := [0, -20, 20, -40, 40]  # перша посилка — просто перед сходами, далі обабіч
var parcels: Array = []
var parcel_tex: Texture2D = load("res://assets/parcel.png")

var parcels_synced := false

func _sync_parcels() -> void:
	var need := Game.arrived_count()
	if need > parcels.size() and parcels_synced:
		Game.show_toast("Доставка прибула! Посилка біля сходів хати (E — забрати)")
		Game.sfx("pickup")
	parcels_synced = true
	while parcels.size() < need:
		var s := Sprite2D.new()
		s.texture = parcel_tex
		var i := parcels.size()
		s.position = PARCEL_SPOT + Vector2(PARCEL_COLS[i % 5], (i / 5) * 14)
		s.offset = Vector2(0, -8)
		s.add_to_group("parcels")
		entities.add_child(s)
		parcels.append(s)
	while parcels.size() > need:
		parcels.pop_back().queue_free()

func _process(delta: float) -> void:
	daylight.color = sky_color(Game.hour)
	_sync_parcels()
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		autosave_timer = 10.0
		Game.save_game()
	_spawn_mice(delta)

static func sky_color(h: float) -> Color:
	var night := Color(0.42, 0.48, 0.78)
	var dawn := Color(1.0, 0.86, 0.8)
	var evening := Color(1.0, 0.82, 0.66)
	if h < 8.0:
		return dawn.lerp(Color.WHITE, (h - 6.0) / 2.0)
	if h < 17.0:
		return Color.WHITE
	if h < 20.0:
		return Color.WHITE.lerp(evening, (h - 17.0) / 3.0)
	return evening.lerp(night, clampf((h - 20.0) / 2.0, 0.0, 1.0))

# ---------------------------------------------------------------- зима
func _build_winter() -> void:
	for p in SNOWMEN:
		_add_prop("res://assets/snowman.png", p, 48, Vector2(18, 8))
	_add_prop("res://assets/xmas_tree.png", XMAS_TREE, 105, Vector2(14, 10))
	var hole_tex: Texture2D = load("res://assets/mouse_hole.png")
	for h in MOUSE_HOLES:
		var s := Sprite2D.new()
		s.texture = hole_tex
		s.position = h
		ground.add_child(s)
	# снігопад: шар над світом, під інтерфейсом
	var layer := CanvasLayer.new()
	layer.layer = 1
	flakes = CPUParticles2D.new()
	flakes.position = Vector2(240, -12)
	flakes.amount = 150
	flakes.lifetime = 8.0
	flakes.preprocess = 8.0
	flakes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	flakes.emission_rect_extents = Vector2(300, 6)
	flakes.direction = Vector2(-0.25, 1)
	flakes.spread = 12.0
	flakes.initial_velocity_min = 16.0
	flakes.initial_velocity_max = 34.0
	flakes.gravity = Vector2(0, 4)
	flakes.scale_amount_min = 1.0
	flakes.scale_amount_max = 2.0
	flakes.color = Color(1, 1, 1, 0.85)
	layer.add_child(flakes)
	add_child(layer)
	get_viewport().size_changed.connect(_fit_snow)
	_fit_snow()

func _fit_snow() -> void:
	var s := get_viewport().get_visible_rect().size
	flakes.position = Vector2(s.x / 2.0, -12)
	flakes.emission_rect_extents = Vector2(s.x / 2.0 + 60.0, 6)

## Миші вилазять з нір, коли на городі щось росте
func _spawn_mice(delta: float) -> void:
	mouse_timer -= delta
	if mouse_timer > 0.0:
		return
	mouse_timer = randf_range(9.0, 16.0)
	var farm = get_tree().get_first_node_in_group("farm")
	if get_tree().get_nodes_in_group("mice").size() >= MAX_MICE or farm == null or farm.pick_for_mouse() < 0:
		return
	spawn_mouse(MOUSE_HOLES.pick_random())
	Game.tutorial_once("mice")  # перша миша — пояснюємо, що робити

func spawn_mouse(hole: Vector2) -> Node2D:
	var m = MOUSE.new()
	m.hole = hole
	m.position = hole
	entities.add_child(m)
	return m

# ---------------------------------------------------------------- город
func _build_farm() -> void:
	_fill(Rect2i(23, 11, 10, 9), T_DIRT)        # земля всередині паркану
	_fill_path(Rect2i(28, 20, 2, 8))            # стежка від хвіртки до дороги
	blocked.append(Rect2(690, 300, 420, 430))
	var farm: Node2D = load("res://scripts/farm.gd").new()
	add_child(farm)
	farm.setup(self)

# ---------------------------------------------------------------- земля і стежки
func _paint_ground() -> void:
	for y in MAP_H:
		for x in MAP_W:
			var t: int = T_GRASS[rng.randi() % T_GRASS.size()]
			if rng.randf() < 0.07:
				t = T_FLOWERS[rng.randi() % 2]
			_set_tile(x, y, t)
	# під'їзд з плитки
	_fill(Rect2i(45, 12, 7, 9), T_PAVER)
	# бруківка: від сходів тераси вниз, головна дорога, до ставка, до під'їзду
	_fill_path(Rect2i(39, 19, 2, 11))
	_fill_path(Rect2i(6, 28, 70, 2))
	_fill_path(Rect2i(27, 30, 2, 9))
	_fill_path(Rect2i(47, 21, 2, 7))
	# ґрунтова стежка на південь
	_fill(Rect2i(39, 30, 2, 17), T_DIRT)
	for r in [Rect2i(39, 19, 2, 11), Rect2i(6, 28, 70, 2), Rect2i(27, 30, 2, 9), Rect2i(47, 21, 2, 7), Rect2i(39, 30, 2, 17)]:
		blocked.append(Rect2(Vector2(r.position) * TILE - Vector2(24, 24), Vector2(r.size) * TILE + Vector2(48, 48)))

func _fill(r: Rect2i, t: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_set_tile(x, y, t)

func _fill_path(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_set_tile(x, y, T_COBBLE[rng.randi() % 2])

func _set_tile(x: int, y: int, t: int) -> void:
	tiles.set_cell(Vector2i(x, y), 0, Vector2i(t, 0))

func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/ground.png")
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for i in src.texture.get_width() / TILE:
		src.create_tile(Vector2i(i, 0))
	return ts

# ---------------------------------------------------------------- будинок з терасою
func _build_house() -> void:
	# будинок: колізія — «відбиток» стін на землі
	_add_prop("res://assets/house.png", HOUSE_BASE, 212, Vector2(206, 110))
	# підлога тераси (плоска, по ній можна ходити)
	var floor_tex: Texture2D = load("res://assets/terrace_floor.png")
	var fl := Sprite2D.new()
	fl.texture = floor_tex
	fl.centered = false
	fl.position = HOUSE_BASE + Vector2(-floor_tex.get_width() / 2.0, 0)
	ground.add_child(fl)
	var half_w := floor_tex.get_width() / 2.0
	# перила: спереду з проходом до сходів, і по боках
	var rail_y := HOUSE_BASE.y + 80
	_add_prop("res://assets/terrace_rail.png", Vector2(HOUSE_BASE.x, rail_y), 28, Vector2.ZERO)
	_add_wall(Rect2(HOUSE_BASE.x - half_w, rail_y - 8, 118, 10))
	_add_wall(Rect2(HOUSE_BASE.x - half_w + 170, rail_y - 8, 118, 10))
	_add_wall(Rect2(HOUSE_BASE.x - half_w, HOUSE_BASE.y, 6, 80))
	_add_wall(Rect2(HOUSE_BASE.x + half_w - 6, HOUSE_BASE.y, 6, 80))
	# меблі
	_add_prop("res://assets/terrace_furniture.png", HOUSE_BASE + Vector2(-90, 66), 72, Vector2(46, 10))
	_add_prop("res://assets/plant_pot.png", HOUSE_BASE + Vector2(-36, 20), 30, Vector2(14, 6))
	_add_prop("res://assets/plant_pot.png", HOUSE_BASE + Vector2(36, 20), 30, Vector2(14, 6))
	_add_prop("res://assets/plant_pot.png", HOUSE_BASE + Vector2(118, 20), 30, Vector2(14, 6))
	var car_mark := Marker2D.new()  # E біля пікапа — меню машини
	car_mark.position = CAR_POS + Vector2(0, -20)
	car_mark.add_to_group("car")
	add_child(car_mark)
	var door := Marker2D.new()  # тут можна поспати (E біля дверей)
	door.position = HOUSE_BASE + Vector2(0, 12)
	door.add_to_group("door")
	add_child(door)
	blocked.append(Rect2(HOUSE_BASE.x - 200, HOUSE_BASE.y - 260, 560, 400))

# ---------------------------------------------------------------- ставок
func _build_pond() -> void:
	var pond: Node2D = load("res://scripts/pond.gd").new()
	pond.position = POND_CENTER
	ground.add_child(pond)
	blocked.append(Rect2(POND_CENTER - Vector2(250, 170), Vector2(500, 340)))

# ---------------------------------------------------------------- дерева, кущі, камені, квіти
func _build_nature() -> void:
	var world := Vector2(MAP_W * TILE, MAP_H * TILE)
	# густий ліс по краях карти
	for ring in 2:
		var step := 52.0
		var inset := 20.0 + ring * 46.0
		var x := inset
		while x < world.x - inset:
			_tree(Vector2(x + rng.randf_range(-10, 10), inset + 30 + rng.randf_range(-8, 8)))
			_tree(Vector2(x + rng.randf_range(-10, 10), world.y - inset + 10 + rng.randf_range(-8, 8)))
			x += step
		var y := inset + 60
		while y < world.y - inset:
			_tree(Vector2(inset + rng.randf_range(-8, 8), y + rng.randf_range(-10, 10)))
			_tree(Vector2(world.x - inset + rng.randf_range(-8, 8), y + rng.randf_range(-10, 10)))
			y += step
	blocked.append(Rect2(PLAYER_START - Vector2(80, 60), Vector2(160, 120)))
	blocked.append(Rect2(CAR_POS - Vector2(110, 90), Vector2(220, 130)))
	for spot in [NPC_POS, DOG_POS, PARCEL_SPOT] + SNOWMEN + MOUSE_HOLES:
		blocked.append(Rect2(spot - Vector2(50, 50), Vector2(100, 90)))
	blocked.append(Rect2(880, 620, 96, 300))  # стежка від хвіртки городу до дороги
	# дерева і кущі всередині
	_scatter(70, func(p): _tree(p), 40.0)
	_scatter(45, func(p): _add_prop("res://assets/bush.png", p, 27, Vector2(30, 8)), 24.0)
	_scatter(30, func(p): _add_prop("res://assets/rock.png", p, 19, Vector2(24, 8)), 20.0)
	# квіти — без колізії, просто прикраса на землі
	var fl_tex: Texture2D = load("res://assets/flowers.png")
	for i in 160:
		var p := Vector2(rng.randf_range(150, world.x - 150), rng.randf_range(150, world.y - 150))
		if _is_blocked(p, 0):
			continue
		var s := Sprite2D.new()
		var at := AtlasTexture.new()
		at.atlas = fl_tex
		at.region = Rect2(24 * (rng.randi() % 3), 0, 24, 18)
		s.texture = at
		s.position = p
		ground.add_child(s)

func _tree(p: Vector2) -> void:
	var kind := rng.randi() % 3
	if kind == 0:
		_add_prop("res://assets/tree_pine.png", p, 105, Vector2(14, 10))
	elif kind == 1:
		_add_prop("res://assets/tree_oak.png", p, 97, Vector2(18, 10))
	else:
		_add_prop("res://assets/tree_oak2.png", p, 97, Vector2(18, 10))

func _scatter(count: int, make: Callable, margin: float) -> void:
	var world := Vector2(MAP_W * TILE, MAP_H * TILE)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var p := Vector2(rng.randf_range(170, world.x - 170), rng.randf_range(200, world.y - 150))
		if _is_blocked(p, margin):
			continue
		make.call(p)
		blocked.append(Rect2(p - Vector2(margin, margin * 0.6), Vector2(margin * 2, margin * 1.2)))
		placed += 1

func _is_blocked(p: Vector2, margin: float) -> bool:
	for r in blocked:
		if r.grow(margin * 0.5).has_point(p):
			return true
	return false

# ---------------------------------------------------------------- допоміжне
## Об'єкт зі спрайтом, «ноги» якого (foot_y — рядок пікселів у картинці) стоять у точці pos.
## collider — розмір прямокутника колізії біля землі (Vector2.ZERO — без колізії).
func _add_prop(tex_path: String, pos: Vector2, foot_y: int, collider: Vector2) -> StaticBody2D:
	var tex: Texture2D = load(tex_path)
	var body := StaticBody2D.new()
	body.position = pos
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -foot_y)
	body.add_child(s)
	if collider != Vector2.ZERO:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = collider
		cs.shape = shape
		cs.position = Vector2(0, -collider.y / 2.0)
		body.add_child(cs)
	entities.add_child(body)
	return body

func _add_wall(r: Rect2, layer := 1) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	body.add_child(cs)
	add_child(body)

func _build_borders() -> void:
	var w := MAP_W * TILE
	var h := MAP_H * TILE
	_add_wall(Rect2(-100, -100, w + 200, 140))
	_add_wall(Rect2(-100, h - 40, w + 200, 140))
	_add_wall(Rect2(-100, -100, 140, h + 200))
	_add_wall(Rect2(w - 40, -100, 140, h + 200))

func _spawn_characters() -> void:
	var player := player_scene.instantiate()
	player.position = PLAYER_START
	entities.add_child(player)
	var npc := npc_scene.instantiate()
	npc.position = NPC_POS
	entities.add_child(npc)
	var baba := baba_scene.instantiate()
	baba.position = BABA_POS
	entities.add_child(baba)
	var dog := dog_scene.instantiate()
	dog.position = DOG_POS
	entities.add_child(dog)
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP_W * TILE
	cam.limit_bottom = MAP_H * TILE
