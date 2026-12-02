extends Node2D
## Світ — місто Заставна з даних OpenStreetMap (tools/gen_city.py → assets/city/).
## Земля — одна картинка-карта (1 піксель = 1 м), її малює шейдер city_ground.gdshader.
## Будівлі й дерева підвантажуються шматками (CHUNK) лише навколо героя — карта величезна.
## Масштаб: 1 тайл = 32 px = 3 м.

const TILE := 32
const CHUNK := 1024.0
const LOAD_R := 2                    # скільки шматків довкола героя тримати
const BUILDING := preload("res://scripts/city_building.gd")
const HOLE := preload("res://scripts/ice_hole.gd")
const GROUND_SHADER := preload("res://scripts/city_ground.gdshader")
const TREES := [["res://assets/tree_pine.png", 105, Vector2(14, 10)], ["res://assets/tree_oak.png", 97, Vector2(18, 10)],
	["res://assets/tree_oak2.png", 97, Vector2(18, 10)]]
# типи землі в map.png (див. tools/gen_city.py)
enum Ground { SNOW, ROAD, STREET, PAVER, TRACK, ICE, FIELD, GRASS, FOREST, YARD, CEMETERY }

var player_scene: PackedScene = load("res://scenes/player.tscn")
var npc_scene: PackedScene = load("res://scenes/npc.tscn")
var daylight := CanvasModulate.new()
var flakes: CPUParticles2D

var city: Dictionary
var world_size := Vector2.ZERO
var map_img: Image
var streets_img: Image               # індекс найближчої вулиці на кожен тайл (0 — нема)
var minimap_tex: Texture2D           # 1 піксель = minimap_k тайлів
var map_scale := 3.0                 # пікселів карти на тайл
var entities: Node2D                 # усе, що сортується по висоті (Y-sort)
var solids: Node2D                   # колізії будівель (без сортування)
var labels_layer: Node2D             # назви вулиць на землі
var chunks := {}                     # Vector2i -> {"b": [...], "t": [...]}
var loaded := {}                     # Vector2i -> [вузли]
var stream_timer := 0.0
var tree_tex: Array = []

var PLAYER_START := Vector2.ZERO
var POST := Vector2.ZERO             # стійка Нової Пошти: онлайн-магазин і видача посилок
var PARCEL_SPOT := Vector2.ZERO
var CAR_POS := Vector2.ZERO
var NPC_POS := Vector2.ZERO
var SQUARE := Vector2.ZERO           # площа біля ратуші: ялинка, сніговики

func _ready() -> void:
	_load_city()
	_build_ground()
	solids = Node2D.new()
	add_child(solids)
	labels_layer = Node2D.new()
	labels_layer.z_index = -1
	add_child(labels_layer)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	_index_chunks()
	_build_holes()
	_build_post()
	_build_borders()
	_spawn_characters()
	add_child(daylight)
	_build_winter()
	add_to_group("world")
	_stream(true)
	Game.playing = true
	Game.play_music()  # після поїздки музика знову грає
	if not Game.pending_world.is_empty():
		load_state(Game.pending_world)
		Game.pending_world = {}
		_stream(true)
		Game.show_toast(Game.return_note if Game.return_note != "" else "Прогрес завантажено. День %d" % Game.day)
		Game.return_note = ""
	else:
		Game.show_toast("Заставна. Біжи — Shift (або джойстик до упору)")

# ---------------------------------------------------------------- дані міста
func _load_city() -> void:
	var f := FileAccess.open("res://assets/city/city.json", FileAccess.READ)
	city = JSON.parse_string(f.get_as_text())
	world_size = Vector2(city["w"], city["h"]) * TILE
	map_scale = float(city.get("map_scale", 3))
	var tex: Texture2D = load("res://assets/city/map.png")
	map_img = tex.get_image()
	if map_img.is_compressed():
		map_img.decompress()
	streets_img = (load("res://assets/city/streets.png") as Texture2D).get_image()
	if streets_img.is_compressed():
		streets_img.decompress()
	minimap_tex = load("res://assets/city/minimap.png")
	PLAYER_START = _v(city["start"])
	POST = _v(city["post"])
	NPC_POS = _v(city["npc"])
	SQUARE = _v(city["townhall"])
	CAR_POS = _v(city["car"])
	for i in TREES.size():
		tree_tex.append(load(TREES[i][0]))

static func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])

func _build_ground() -> void:
	var g := Sprite2D.new()
	g.texture = load("res://assets/city/map.png")
	g.centered = false
	g.scale = Vector2.ONE * (TILE / map_scale)
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("map_tex", g.texture)
	mat.set_shader_parameter("atlas", load("res://assets/city/tiles.png"))
	mat.set_shader_parameter("texel_px", TILE / map_scale)
	g.material = mat
	g.z_index = -2
	add_child(g)

## Назва вулиці під точкою світу (або порожньо)
func street_at(pos: Vector2) -> String:
	var x := clampi(int(pos.x / TILE), 0, streets_img.get_width() - 1)
	var y := clampi(int(pos.y / TILE), 0, streets_img.get_height() - 1)
	var i := int(round(streets_img.get_pixel(x, y).r * 255.0))
	return city["streets"][i - 1] if i > 0 else ""

## Тип землі під точкою світу
func ground_at(pos: Vector2) -> int:
	var k := map_scale / TILE
	var x := clampi(int(pos.x * k), 0, map_img.get_width() - 1)
	var y := clampi(int(pos.y * k), 0, map_img.get_height() - 1)
	return int(round(map_img.get_pixel(x, y).r * 255.0))

# ---------------------------------------------------------------- підвантаження шматками
func _chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))

func _index_chunks() -> void:
	for b in city["buildings"]:
		var p: Array = b["p"]
		var maxy := -INF
		var sx := 0.0
		for i in range(0, p.size(), 2):
			maxy = maxf(maxy, p[i + 1])
			sx += p[i]
		var c := _chunk_of(Vector2(sx / (p.size() / 2), maxy))
		if not chunks.has(c):
			chunks[c] = {"b": [], "t": [], "l": []}
		chunks[c]["b"].append(b)
	for t in city["trees"]:
		var c := _chunk_of(Vector2(t[0], t[1]))
		if not chunks.has(c):
			chunks[c] = {"b": [], "t": [], "l": []}
		chunks[c]["t"].append(t)
	for l in city["labels"]:
		var c := _chunk_of(Vector2(l[0], l[1]))
		if not chunks.has(c):
			chunks[c] = {"b": [], "t": [], "l": []}
		chunks[c]["l"].append(l)

## Тримаємо в сцені тільки шматки довкола героя
func _stream(force := false) -> void:
	var hero = get_tree().get_first_node_in_group("player")
	if hero == null:
		return
	var hc := _chunk_of(hero.global_position)
	var want := {}
	for dy in range(-LOAD_R, LOAD_R + 1):
		for dx in range(-LOAD_R, LOAD_R + 1):
			want[hc + Vector2i(dx, dy)] = true
	for c in loaded.keys():
		if not want.has(c):
			for n in loaded[c]:
				if is_instance_valid(n):
					n.queue_free()
			loaded.erase(c)
	var budget := 99999 if force else 2      # без ривків: по два шматки за раз
	for c in want:
		if loaded.has(c) or budget <= 0:
			continue
		budget -= 1
		var nodes: Array = []
		if chunks.has(c):
			for b in chunks[c]["b"]:
				var node := BUILDING.new()
				node.setup(b, solids)
				entities.add_child(node)
				nodes.append(node)
			for t in chunks[c]["t"]:
				nodes.append(_tree(Vector2(t[0], t[1]), int(t[2])))
			for l in chunks[c]["l"]:
				var lab := StreetLabel.new()
				lab.text = city["streets"][int(l[2])]
				lab.position = Vector2(l[0], l[1])
				labels_layer.add_child(lab)
				nodes.append(lab)
		loaded[c] = nodes

func loaded_buildings() -> int:
	var n := 0
	for c in loaded:
		for node in loaded[c]:
			if node is BUILDING:
				n += 1
	return n

## Ключ Y-сортування для героя: перед стіною будівлі — малюємо після неї, за стіною — до неї
## (будівлі сортуються за своїм ключем sk, а «передня лінія» в повернутих/Г-подібних будинків не горизонтальна)
var faded := {}                      # будівлі, що зараз напівпрозорі (герой за ними)

func hero_sort_key(pos: Vector2) -> float:
	var key := pos.y
	var lo := -INF
	var hi := INF
	var now_faded := {}
	var hc := _chunk_of(pos)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for n in loaded.get(hc + Vector2i(dx, dy), []):
				if not (n is BUILDING) or not is_instance_valid(n):
					continue
				var b: BUILDING = n
				if pos.x < b.base.x + b.minx - 14.0 or pos.x > b.base.x + b.maxx + 14.0:
					continue
				if pos.y < b.base.y - b.h - 260.0 or pos.y > b.sk + 60.0:
					continue
				if pos.y >= b.front_abs(pos.x) - 1.0:
					lo = maxf(lo, b.sk + 0.5)       # перед стіною
				else:
					hi = minf(hi, b.sk - 0.5)       # за будівлею
					if pos.y > b.top_abs + 6.0:   # дах/стіна затуляє героя — будівля напівпрозора
						now_faded[b] = true
	if key < lo:
		key = lo
	if key > hi:
		key = hi
	for b in faded:
		if is_instance_valid(b) and not now_faded.has(b):
			b.modulate.a = 1.0
	for b in now_faded:
		b.modulate.a = 0.55
	faded = now_faded
	return key

func _tree(p: Vector2, kind: int) -> Node2D:
	return _add_prop(tree_tex[kind], p, TREES[kind][1], TREES[kind][2])

# ---------------------------------------------------------------- збереження світу
var autosave_timer := 10.0

func save_state() -> Dictionary:
	var hero = get_tree().get_first_node_in_group("player")
	var npcs := {}
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			npcs["grouch_met"] = n.met
	return {"player": [hero.global_position.x, hero.global_position.y], "hp": hero.hp, "npcs": npcs}

func load_state(w: Dictionary) -> void:
	var hero = get_tree().get_first_node_in_group("player")
	if w.has("player"):
		var p := Vector2(w["player"][0], w["player"][1])
		if Rect2(Vector2.ZERO, world_size).has_point(p):   # старі збереження (з хутора) — на старт
			hero.global_position = p
		hero.get_node("Camera2D").reset_smoothing()
	if w.has("hp"):
		hero.hp = int(w["hp"])
		Game.hp_changed.emit(hero.hp, hero.max_hp)
	var npcs: Dictionary = w.get("npcs", {})
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			n.met = npcs.get("grouch_met", false)
	Game.inventory_changed.emit()
	Game.fish_changed.emit(Game.fish_count, Game.fish_value)

# ---------------------------------------------------------------- поверхня під ногами (для звуку кроків)
func surface_at(pos: Vector2) -> String:
	var g := ground_at(pos)
	if g in [Ground.ROAD, Ground.STREET, Ground.PAVER, Ground.YARD, Ground.ICE]:
		return "stone"
	return "snow"

# ---------------------------------------------------------------- пошта і посилки
const PARCEL_COLS := [0, -20, 20, -40, 40]  # перша посилка — просто біля стійки, далі обабіч
var parcels: Array = []
var parcel_tex: Texture2D = load("res://assets/parcel.png")
var parcels_synced := false

func _build_post() -> void:
	PARCEL_SPOT = POST + Vector2(0, 26)
	# стійка-вивіска Нової Пошти: червона, щоб було видно здалеку
	var stand := _add_prop(_post_sign(), POST, 44, Vector2(26, 8))
	stand.add_to_group("door")       # E біля стійки — онлайн-магазин
	_add_prop(load("res://assets/car.png"), CAR_POS, 78, Vector2(150, 22))
	var car_mark := Marker2D.new()   # E біля пікапа — меню машини
	car_mark.position = CAR_POS + Vector2(0, -20)
	car_mark.add_to_group("car")
	add_child(car_mark)

func _post_sign() -> Texture2D:
	var img := Image.create(30, 46, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(13, 20, 4, 24), Color8(60, 60, 70))
	img.fill_rect(Rect2i(1, 1, 28, 21), Color8(34, 30, 40))
	img.fill_rect(Rect2i(2, 2, 26, 19), Color8(218, 38, 46))
	img.fill_rect(Rect2i(8, 7, 3, 9), Color.WHITE)            # «N»-подібний знак
	img.fill_rect(Rect2i(19, 7, 3, 9), Color.WHITE)
	img.fill_rect(Rect2i(11, 9, 8, 3), Color.WHITE)
	img.fill_rect(Rect2i(10, 44, 10, 2), Color8(34, 30, 40))
	return ImageTexture.create_from_image(img)

func _sync_parcels() -> void:
	var need := Game.arrived_count()
	if need > parcels.size() and parcels_synced:
		Game.show_toast("Посилка прибула на Нову Пошту (червона вивіска в центрі) — E, щоб забрати")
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
	stream_timer -= delta
	if stream_timer <= 0.0:
		stream_timer = 0.2
		_stream()
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		autosave_timer = 10.0
		Game.save_game()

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

# ---------------------------------------------------------------- водойми: ополонки
func _build_holes() -> void:
	for h in city["holes"]:
		var node := HOLE.new()
		node.position = _v(h)
		add_child(node)

# ---------------------------------------------------------------- зима: ялинка, сніговики, снігопад
func _build_winter() -> void:
	_add_prop(load("res://assets/xmas_tree.png"), _v(city["xmas"]), 105, Vector2(14, 10))
	for p in city["snowmen"]:
		_add_prop(load("res://assets/snowman.png"), _v(p), 48, Vector2(18, 8))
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

# ---------------------------------------------------------------- назва вулиці на землі
class StreetLabel extends Node2D:
	var text := ""
	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var at := Vector2(-w / 2.0, 4).round()
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color8(30, 34, 52, 200))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color8(250, 246, 214))

# ---------------------------------------------------------------- допоміжне
## Об'єкт зі спрайтом, «ноги» якого (foot_y — рядок пікселів у картинці) стоять у точці pos.
func _add_prop(tex: Texture2D, pos: Vector2, foot_y: int, collider: Vector2) -> StaticBody2D:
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

func _add_wall(r: Rect2) -> void:
	var body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	body.add_child(cs)
	add_child(body)

func _build_borders() -> void:
	var w := world_size.x
	var h := world_size.y
	_add_wall(Rect2(-100, -100, w + 200, 120))
	_add_wall(Rect2(-100, h - 20, w + 200, 120))
	_add_wall(Rect2(-100, -100, 120, h + 200))
	_add_wall(Rect2(w - 20, -100, 120, h + 200))

func _spawn_characters() -> void:
	var player := player_scene.instantiate()
	player.position = PLAYER_START
	entities.add_child(player)
	var npc := npc_scene.instantiate()
	npc.position = NPC_POS
	entities.add_child(npc)
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(world_size.x)
	cam.limit_bottom = int(world_size.y)
