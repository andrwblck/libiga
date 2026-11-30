extends Node2D
## Город: паркан, 3 грядки по 6 лунок, бочка з водою, опудало.
## Одна кнопка E — гра сама вирішує, що зробити з лункою перед героєм:
## скопати → посадити → полити; вночі може вилізти бур'ян (полоти) або колорадський жук (обприскати);
## достигле — зібрати. Росте тільки полите і доглянуте — на кожен новий день.

const SOIL := preload("res://assets/soil.png")
const CROPS_TEX := preload("res://assets/crops.png")
const WEEDS_TEX := preload("res://assets/weeds.png")
const PEST_TEX := preload("res://assets/pest.png")
const CW := 32
const CH := 44

# межі городу (пікселі світу)
const AREA := Rect2(736, 352, 320, 288)
const GATE_X := Vector2(896, 960)
const COLS := 6
const ROW_Y := [404, 484, 564]
const FIRST_X := 816
const BARREL := Vector2(1022, 420)
const WEED_CHANCE := 0.25
const FENCE_LAYER := 16  # фізичний шар 5
const PEST_CHANCE := 0.3

var plots: Array = []      # кожна лунка — Dictionary зі станом і вузлами
var highlight := Line2D.new()
var main  # сцена світу (main.gd): дає ground, entities, _add_prop, _add_wall

func setup(world: Node2D) -> void:
	main = world
	add_to_group("farm")
	_build_fence()
	_build_plots()
	main._add_prop("res://assets/barrel.png", BARREL, 30, Vector2(20, 8))
	main._add_prop("res://assets/scarecrow.png", Vector2(768, 500), 58, Vector2(10, 6))
	main._add_prop("res://assets/garden_sign.png", Vector2(860, 676), 32, Vector2(6, 4))
	highlight.width = 1.0
	highlight.default_color = Color(1, 1, 0.8, 0.85)
	highlight.closed = true
	highlight.points = PackedVector2Array([Vector2(-15, -15), Vector2(15, -15), Vector2(15, 15), Vector2(-15, 15)])
	highlight.z_index = -1
	highlight.hide()
	main.ground.add_child(highlight)
	Game.day_changed.connect(_on_new_day)

func _build_fence() -> void:
	var x := AREA.position.x
	while x < AREA.end.x:
		main._add_prop("res://assets/fence.png", Vector2(x + 16, AREA.position.y), 26, Vector2.ZERO)
		if x + 16 < GATE_X.x or x + 16 > GATE_X.y:
			main._add_prop("res://assets/fence.png", Vector2(x + 16, AREA.end.y), 26, Vector2.ZERO)
		x += 32
	var y := AREA.position.y + 8
	while y < AREA.end.y:
		main._add_prop("res://assets/fence_v.png", Vector2(AREA.position.x + 2, y + 32), 32, Vector2.ZERO)
		main._add_prop("res://assets/fence_v.png", Vector2(AREA.end.x - 4, y + 32), 32, Vector2.ZERO)
		y += 32
	# паркан — на шарі 5 (16): блокує героя і пса, але банка через нього перелітає
	main._add_wall(Rect2(AREA.position.x, AREA.position.y - 8, AREA.size.x, 10), FENCE_LAYER)
	main._add_wall(Rect2(AREA.position.x, AREA.end.y - 8, GATE_X.x - AREA.position.x, 10), FENCE_LAYER)
	main._add_wall(Rect2(GATE_X.y, AREA.end.y - 8, AREA.end.x - GATE_X.y, 10), FENCE_LAYER)
	main._add_wall(Rect2(AREA.position.x - 4, AREA.position.y, 10, AREA.size.y), FENCE_LAYER)
	main._add_wall(Rect2(AREA.end.x - 6, AREA.position.y, 10, AREA.size.y), FENCE_LAYER)

func _build_plots() -> void:
	for ry in ROW_Y:
		for c in COLS:
			var center := Vector2(FIRST_X + c * 32, ry)
			var soil := Sprite2D.new()
			soil.texture = _soil_tex(0)
			soil.position = center
			main.ground.add_child(soil)
			var crop := Node2D.new()  # у шарі з Y-сортуванням — герой ходить і перед, і за рослинами
			crop.position = center + Vector2(0, 10)
			var plant := _sprite(CROPS_TEX)
			var weeds := _sprite(WEEDS_TEX)
			var pest := _sprite(PEST_TEX)
			crop.add_child(plant)
			crop.add_child(weeds)
			crop.add_child(pest)
			main.entities.add_child(crop)
			plots.append({
				"center": center, "tilled": false, "crop": "", "growth": 0, "watered": false,
				"weeds": false, "pest": false, "soil": soil, "plant": plant, "weeds_spr": weeds, "pest_spr": pest,
			})
			_refresh(plots.size() - 1)

func _sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-CW / 2.0, -CH)
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, CW, CH)
	s.hide()
	return s

func _soil_tex(i: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = SOIL
	at.region = Rect2(i * 32, 0, 32, 32)
	return at

# ---------------------------------------------------------------- стан лунки
func stage(p: Dictionary) -> int:
	if p["crop"] == "":
		return -1
	var days: int = Game.CROPS[p["crop"]]["days"]
	if p["growth"] >= days:
		return 3
	return mini(2, int(p["growth"] * 3 / days))

func is_ripe(p: Dictionary) -> bool:
	return stage(p) == 3

func _refresh(i: int) -> void:
	var p: Dictionary = plots[i]
	p["soil"].texture = _soil_tex(0 if not p["tilled"] else (2 if p["watered"] else 1))
	var plant: Sprite2D = p["plant"]
	if p["crop"] == "":
		plant.hide()
	else:
		plant.show()
		plant.region_rect = Rect2(stage(p) * CW, Game.CROPS[p["crop"]]["idx"] * CH, CW, CH)
	p["weeds_spr"].visible = p["weeds"]
	p["pest_spr"].visible = p["pest"]

## Що зробить E з цією лункою (для підказки і для дії)
func action_for(i: int) -> String:
	var p: Dictionary = plots[i]
	if p["pest"]:
		return "spray"
	if p["weeds"]:
		return "weed"
	if not p["tilled"]:
		return "till"
	if p["crop"] == "":
		return "plant"
	if is_ripe(p):
		return "harvest"
	if not p["watered"]:
		return "water"
	return "wait"

## Лунка перед героєм (або -1)
func target_plot(pos: Vector2, aim: Vector2) -> int:
	var probe := pos + aim * 18.0 + Vector2(0, -4)
	var best := -1
	var best_d := 26.0
	for i in plots.size():
		var c: Vector2 = plots[i]["center"]
		if absf(probe.x - c.x) <= 16 and absf(probe.y - c.y) <= 16:
			return i
		var d := pos.distance_to(c)
		if d < best_d:
			best_d = d
			best = i
	return best

func near_barrel(pos: Vector2) -> bool:
	return pos.distance_to(BARREL) < 36

## Спроба взаємодії: повертає назву інструмента для анімації ("" — нічого не зроблено тут)
func interact(player: Node2D) -> String:
	if near_barrel(player.global_position):
		Game.water = Game.CAN_MAX
		Game.inventory_changed.emit()
		Game.sfx("water")
		Game.show_toast("Набрав повну лійку (%d)" % Game.CAN_MAX)
		return "can"
	var i := target_plot(player.global_position, player.aim)
	if i < 0:
		return ""
	return do_action(i)

func do_action(i: int) -> String:
	var p: Dictionary = plots[i]
	var tool := ""
	match action_for(i):
		"spray":
			p["pest"] = false
			Game.sfx("spray")
			Game.show_toast("Обприскав від колорадського жука!")
			tool = "spray"
		"weed":
			p["weeds"] = false
			Game.sfx("pluck")
			Game.show_toast("Прополов бур'ян")
			tool = "hand"
		"till":
			p["tilled"] = true
			Game.sfx("dig")
			Game.show_toast("Скопав лунку")
			tool = "hoe"
		"plant":
			var id := Game.selected_seed
			if Game.seeds.get(id, 0) <= 0:
				Game.show_toast("Нема насіння. Q — інше, або купи у Баби Галі")
				return "none"
			Game.add_item("seeds", id, -1)
			p["crop"] = id
			p["growth"] = 0
			Game.sfx("plant")
			Game.show_toast("Посадив: %s. Тепер полий!" % Game.CROPS[id]["name"])
			tool = "hand"
		"water":
			if Game.water <= 0:
				Game.show_toast("Лійка порожня — набери води в бочці")
				return "none"
			Game.water -= 1
			Game.inventory_changed.emit()
			p["watered"] = true
			Game.sfx("water")
			Game.show_toast("Полив. У лійці лишилось %d" % Game.water)
			tool = "can"
		"harvest":
			var crop: Dictionary = Game.CROPS[p["crop"]]
			Game.add_item("produce", p["crop"], crop["yield"])
			Game.sfx("harvest")
			Game.show_toast("Зібрав %d × %s! %s" % [crop["yield"], crop["short"], crop["joke"]])
			p["crop"] = ""
			p["growth"] = 0
			tool = "hand"
		"wait":
			var c: Dictionary = Game.CROPS[p["crop"]]
			Game.show_toast("%s росте: %d з %d днів. Вже полито — чекай ранку" % [c["short"], p["growth"], c["days"]])
			return "none"
	_refresh(i)
	return tool

# ---------------------------------------------------------------- збереження
const SAVED_KEYS := ["tilled", "crop", "growth", "watered", "weeds", "pest"]

func save_state() -> Array:
	var out := []
	for p in plots:
		var d := {}
		for k in SAVED_KEYS:
			d[k] = p[k]
		out.append(d)
	return out

func load_state(saved: Array) -> void:
	for i in mini(saved.size(), plots.size()):
		for k in SAVED_KEYS:
			if saved[i].has(k):
				plots[i][k] = int(saved[i][k]) if k == "growth" else saved[i][k]
		_refresh(i)

# ---------------------------------------------------------------- миші
## Яку лунку погризти: спершу достиглі, потім будь-які з рослиною (-1 — нема чого)
func pick_for_mouse() -> int:
	var ripe := []
	var any := []
	for i in plots.size():
		if plots[i]["crop"] != "":
			any.append(i)
			if is_ripe(plots[i]):
				ripe.append(i)
	if not ripe.is_empty():
		return ripe.pick_random()
	return any.pick_random() if not any.is_empty() else -1

## Миша з'їдає рослину. Повертає, що вкрадено ("" — вже нічого нема)
func steal(i: int) -> String:
	var p: Dictionary = plots[i]
	var crop: String = p["crop"]
	if crop == "":
		return ""
	p["crop"] = ""
	p["growth"] = 0
	_refresh(i)
	return crop

# ---------------------------------------------------------------- новий день
func _on_new_day(_d: int) -> void:
	for i in plots.size():
		var p: Dictionary = plots[i]
		if p["crop"] != "" and p["watered"] and not p["weeds"] and not p["pest"] and not is_ripe(p):
			p["growth"] += 1
		p["watered"] = false
		if p["tilled"] and not p["weeds"] and randf() < WEED_CHANCE:
			p["weeds"] = true
		if p["crop"] != "" and Game.CROPS[p["crop"]]["pest"] and not is_ripe(p) and randf() < PEST_CHANCE:
			p["pest"] = true
		_refresh(i)

# ---------------------------------------------------------------- підсвітка лунки перед героєм
func _process(_delta: float) -> void:
	var hero = get_tree().get_first_node_in_group("player")
	if hero == null or not AREA.grow(10).has_point(hero.global_position):
		highlight.hide()
		return
	Game.tutorial_once("farm")  # перший вхід на город
	var i := target_plot(hero.global_position, hero.aim)
	if i < 0:
		highlight.hide()
		return
	highlight.position = plots[i]["center"]
	highlight.show()
