extends Control
## Мінімапа в куті (північ — угорі) і повна карта міста (M або дотик по мінімапі).
## Картинка — assets/city/minimap.png (1 піксель = minimap_k тайлів), позначки беремо зі світу (main.gd).

const W := 92.0
const H := 70.0
const INK := Color8(24, 20, 30)
var world
var full := false            # повна карта відкрита
var font: Font = ThemeDB.fallback_font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world):
		world = get_tree().get_first_node_in_group("world")
	var s := get_viewport().get_visible_rect().size
	if full:
		position = Vector2.ZERO
		size = s
	else:
		position = Vector2(s.x - W - 8, 34)
		size = Vector2(W, H)
	queue_redraw()

func _k() -> float:
	return world.TILE * float(world.city.get("minimap_k", 2))     # пікселів світу в пікселі мінімапи

func _gui_input(event: InputEvent) -> void:
	# дотик на телефоні теж приходить як клік мишею (емуляція) — тож лише миша, інакше спрацює двічі
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		toggle()
		accept_event()

func toggle() -> void:
	full = not full
	Game.in_dialogue = full
	Game.sfx("click")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") or (full and event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		toggle()

func _marks() -> Array:
	# [світова точка, колір, підпис]
	var m := [[world.POST, Color8(222, 40, 48), "Нова Пошта"], [world.NPC_POS, Color8(80, 200, 90), "Бурчун"],
		[world.CAR_POS, Color8(120, 130, 70), "Пікап"]]
	return m

func _draw() -> void:
	if world == null or Game.tutorial.is_open():
		return
	var hero = get_tree().get_first_node_in_group("player")
	if hero == null:
		return
	var tex: Texture2D = world.minimap_tex
	var k := _k()
	if not full:
		var c: Vector2 = hero.global_position / k
		var src := Rect2(c - Vector2(W, H) / 2.0, Vector2(W, H))
		draw_rect(Rect2(Vector2(-2, -2), Vector2(W + 4, H + 4)), INK)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, Vector2(W, H)), src)
		for h in world.city["holes"]:
			var p: Vector2 = Vector2(h[0], h[1]) / k - src.position
			if Rect2(Vector2.ZERO, Vector2(W, H)).has_point(p):
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color8(30, 60, 120))
		for m in _marks():
			var p: Vector2 = m[0] / k - src.position
			if Rect2(Vector2(2, 2), Vector2(W - 4, H - 4)).has_point(p):
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), m[1])
			else:   # за краєм — стрілка-підказка на рамці
				var e := (Vector2(W, H) / 2.0 + (p - Vector2(W, H) / 2.0).limit_length(1e6).normalized() * 200.0).clamp(Vector2(2, 2), Vector2(W - 3, H - 3))
				draw_rect(Rect2(e - Vector2(1.5, 1.5), Vector2(3, 3)), m[1])
		var me := Vector2(W, H) / 2.0
		draw_rect(Rect2(me - Vector2(2, 2), Vector2(5, 5)), INK)
		draw_rect(Rect2(me - Vector2(1, 1), Vector2(3, 3)), Color8(255, 224, 74))
		draw_string_outline(font, Vector2(2, H - 3), "M — карта", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, INK)
		draw_string(font, Vector2(2, H - 3), "M — карта", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		return
	# повна карта: уся мінімапа вписана в екран
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.08, 0.86))
	var ts := Vector2(tex.get_width(), tex.get_height())
	var sc := minf((size.x - 150.0) / ts.x, (size.y - 24.0) / ts.y)
	var dst := Rect2(Vector2(12, 12), ts * sc)
	draw_rect(dst.grow(2), INK)
	draw_texture_rect(tex, dst, false)
	var to_scr := func(wp: Vector2) -> Vector2: return dst.position + wp / k * sc
	for h in world.city["holes"]:
		var p: Vector2 = to_scr.call(Vector2(h[0], h[1]))
		draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color8(30, 60, 120))
	for m in _marks():
		var p: Vector2 = to_scr.call(m[0])
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), INK)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), m[1])
	var me: Vector2 = to_scr.call(hero.global_position)
	var blink := int(Time.get_ticks_msec() / 300) % 2 == 0
	draw_rect(Rect2(me - Vector2(4, 4), Vector2(8, 8)), INK)
	draw_rect(Rect2(me - Vector2(3, 3), Vector2(6, 6)), Color8(255, 224, 74) if blink else Color.WHITE)
	# легенда праворуч
	var x := dst.end.x + 14
	var y := 30.0
	var title := "Заставна"
	draw_string_outline(font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, INK)
	draw_string(font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fbe14a"))
	y += 20
	var street: String = world.street_at(hero.global_position)
	for row in [[Color8(255, 224, 74), "Ти тут" + ("" if street == "" else ":")], [null, street]] + \
			_marks().map(func(m): return [m[1], m[2]]) + [[Color8(30, 60, 120), "Ополонки"]]:
		if row[1] == "":
			continue
		if row[0] != null:
			draw_rect(Rect2(Vector2(x, y - 7), Vector2(6, 6)), row[0])
		draw_string_outline(font, Vector2(x + 10, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, 110, 10, 3, INK)
		draw_string(font, Vector2(x + 10, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, 110, 10, Color.WHITE)
		y += 15
	y += 8
	for line in ["M, Esc або дотик —", "закрити"]:
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("c8c0d0"))
		y += 12
