extends Control
## Стрім: вид з веб-камери. У чаті справа йдуть коментарі-закарлючки на зеленуватому (нормальний)
## або червонуватому (токсичний) тлі. Перетягни коментар на 👍 ЛАЙК або 🔨 БАН.
## Правильно — монети (і серія множить), помилка — мінус репутація. Репутація 0 — стрім закрили.

const MSG_W := 150.0
const MSG_H := 24.0
const CHAT_GAP := 4.0
const LIFETIME := 9.0           # скільки повідомлення живе в чаті
const LIKE_COINS := 2
const BAN_COINS := 3
const WRONG_REP := 10
const MISSED_TOXIC_REP := 4
const CUSTOM_BG := "res://assets/stream_bg.png"

var bg := TextureRect.new()
var hero := TextureRect.new()
var mic := TextureRect.new()
var desk := TextureRect.new()
var hud := Label.new()
var end_btn := Button.new()
var popup := PanelContainer.new()
var popup_label := Label.new()

var messages: Array = []        # {good, tint, glyphs, name_glyphs, name_col, age, pos}
var dragging = null
var drag_offset := Vector2.ZERO
var spawn_timer := 1.0
var donate_timer := 25.0
var elapsed := 0.0
var combo := 0
var viewers := 12
var earned := 0
var shake := 0.0
var ended := false
var floaters: Array = []        # спливаючі «+3» / «-10»
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for t in [bg, hero, mic, desk]:
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(t)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Якщо є готова картинка кімнати (assets/stream_bg.png) — вона і є вся сцена:
	# кімната, герой, пес, стіл. Інакше — збірка з намальованих частин.
	if ResourceLoader.exists(CUSTOM_BG):
		bg.texture = load(CUSTOM_BG)
		if bg.texture.get_width() > 700:
			bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # велику картинку зменшуємо плавно
		for t in [hero, desk, mic]:
			t.hide()
	else:
		bg.texture = load("res://assets/stream_room.png")
		hero.texture = load("res://assets/stream_hero.png")
		desk.texture = load("res://assets/stream_desk.png")
		mic.texture = load("res://assets/stream_mic.png")

	hud.position = Vector2(8, 6)
	_style(hud, 11, Color.WHITE)
	add_child(hud)
	end_btn.text = "Завершити стрім"
	end_btn.position = Vector2(8, 40)
	end_btn.custom_minimum_size = Vector2(120, 22)
	preload("res://scripts/menu.gd")._style_button(end_btn)
	end_btn.add_theme_font_size_override("font_size", 10)
	end_btn.pressed.connect(finish)
	add_child(end_btn)

	popup.add_theme_stylebox_override("panel", preload("res://scripts/menu.gd").panel_style())
	_style(popup_label, 13, Color("fbe14a"))
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_child(popup_label)
	popup.hide()
	add_child(popup)

	get_viewport().size_changed.connect(_layout)
	_layout()
	Game.play_music()
	Game.sfx("pickup")
	_toast("В ЕФІРІ! Тягни коментарі: зелені — на ЛАЙК, червоні — на БАН")

func _layout() -> void:
	var s := get_viewport_rect().size
	hero.position = Vector2(s.x / 2.0 - 84 - 40, s.y - 70 - 170 + 30)
	desk.position = Vector2((s.x - 480) / 2.0 - 40, s.y - 70)
	mic.position = Vector2(s.x / 2.0 - 175 - 40, s.y - 178)

func _style(l: Label, size: int, col: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("18141c"))
	l.add_theme_constant_override("outline_size", 4)

# ---------------------------------------------------------------- геометрія
func chat_rect() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(s.x - MSG_W - 14, 6, MSG_W + 8, s.y - 12)

func like_center() -> Vector2:
	var s := get_viewport_rect().size
	return Vector2(s.x / 2.0 - 40 - 58, s.y - 42)

func ban_center() -> Vector2:
	var s := get_viewport_rect().size
	return Vector2(s.x / 2.0 - 40 + 58, s.y - 42)

const BTN_R := 32.0

func _msg_rect(m: Dictionary) -> Rect2:
	return Rect2(m["pos"], Vector2(MSG_W, MSG_H))

# ---------------------------------------------------------------- коментарі
func difficulty() -> float:
	return clampf(elapsed / 120.0, 0.0, 1.0)  # за 2 хвилини — максимум

func spawn_message(good: Variant = null) -> Dictionary:
	var is_good: bool = good if good != null else rng.randf() < 0.55
	# чим довше стрім — тим блідіший відтінок (важче розрізнити)
	var tint := lerpf(0.75, 0.32, difficulty()) * rng.randf_range(0.85, 1.15)
	var m := {
		"good": is_good, "tint": tint, "age": 0.0,
		"glyphs": _scribble(rng.randi_range(9, 15)), "name_glyphs": _scribble(rng.randi_range(4, 7)),
		"name_col": Color.from_hsv(rng.randf(), 0.6, 1.0),
		"pos": Vector2(chat_rect().position.x + 4, get_viewport_rect().size.y),
	}
	messages.append(m)
	return m

## Закарлючки замість букв: кожна «буква» — ламана з 3-4 точок
func _scribble(n: int) -> Array:
	var out := []
	for i in n:
		var pts := PackedVector2Array()
		for k in rng.randi_range(3, 4):
			pts.append(Vector2(rng.randf_range(0, 5), rng.randf_range(0, 7)))
		out.append(pts)
	return out

func judge(m: Dictionary, liked: bool) -> void:
	messages.erase(m)
	var at: Vector2 = like_center() if liked else ban_center()
	if liked == m["good"]:
		combo += 1
		var mult := 1 + combo / 5
		var coins: int = (LIKE_COINS if liked else BAN_COINS) * mult
		Game.add_gold(coins)
		earned += coins
		Game.reputation = mini(100, Game.reputation + 1)
		viewers += rng.randi_range(1, 3)
		Game.sfx("coin")
		_float("+%d" % coins + (" x%d" % mult if mult > 1 else ""), at, Color("7ee05a"))
	else:
		combo = 0
		Game.reputation = maxi(0, Game.reputation - WRONG_REP)
		viewers = maxi(3, viewers - rng.randi_range(2, 5))
		shake = 0.35
		Game.sfx("fail")
		_float("-%d реп" % WRONG_REP, at, Color("ff5050"))
		_check_reputation()

func _check_reputation() -> void:
	if Game.reputation <= 0 and not ended:
		ended = true
		popup_label.text = "Стрім заблоковано!\nРепутація впала до нуля.\nЗароблено: %d" % earned
		_show_popup()
		get_tree().create_timer(2.5).timeout.connect(finish)

func _float(text: String, at: Vector2, col: Color) -> void:
	floaters.append({"text": text, "pos": at + Vector2(-14, -40), "col": col, "t": 1.0})

func _toast(text: String) -> void:
	_float(text, Vector2(get_viewport_rect().size.x / 2.0 - 150, 110), Color.WHITE)
	floaters[-1]["t"] = 3.0

func _show_popup() -> void:
	var s := get_viewport_rect().size
	popup.position = Vector2(s.x / 2.0 - 110, s.y / 2.0 - 50)
	popup.custom_minimum_size = Vector2(220, 0)
	popup.show()

# ---------------------------------------------------------------- цикл
func _process(delta: float) -> void:
	if ended:
		queue_redraw()
		return
	elapsed += delta
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = lerpf(1.7, 0.75, difficulty()) * rng.randf_range(0.7, 1.3)
		spawn_message()
		Game.sfx("talk")
	donate_timer -= delta
	if donate_timer <= 0.0:
		donate_timer = rng.randf_range(20.0, 35.0)
		var d := rng.randi_range(5, 25)
		Game.add_gold(d)
		earned += d
		Game.sfx("quest")
		_toast("ДОНАТ +%d! «на банку»" % d)
	# повідомлення пливуть угору; найстаріші — зверху
	var target_y := get_viewport_rect().size.y - MSG_H - 10
	for i in range(messages.size() - 1, -1, -1):
		var m: Dictionary = messages[i]
		m["age"] += delta
		if m == dragging:
			continue
		var mp: Vector2 = m["pos"]
		mp.x = chat_rect().position.x + 4
		mp.y = lerpf(mp.y, target_y, minf(1.0, delta * 10.0))
		m["pos"] = mp
		target_y -= MSG_H + CHAT_GAP
	# що виїхало за верх або застаріло — зникає; пропущений токсик б'є по репутації
	for m in messages.duplicate():
		if m != dragging and (m["pos"].y < -MSG_H or m["age"] > LIFETIME):
			messages.erase(m)
			if not m["good"]:
				combo = 0
				Game.reputation = maxi(0, Game.reputation - MISSED_TOXIC_REP)
				_float("токсик лишився: -%d" % MISSED_TOXIC_REP, chat_rect().position + Vector2(0, 20), Color("ff7070"))
				_check_reputation()
	for f in floaters.duplicate():
		f["t"] -= delta
		var fp: Vector2 = f["pos"]
		fp.y -= 18.0 * delta
		f["pos"] = fp
		if f["t"] <= 0.0:
			floaters.erase(f)
	shake = maxf(0.0, shake - delta)
	position = Vector2(randf_range(-3, 3), randf_range(-3, 3)) if shake > 0.0 else Vector2.ZERO
	if hero.visible:
		hero.position.y = get_viewport_rect().size.y - 210 + sin(elapsed * 2.0) * 1.0  # дихає
	hud.text = "LIVE   глядачі: %d   золото: %d (+%d)\nрепутація: %d   серія: %d" % [viewers, Game.gold, earned, Game.reputation, combo]
	queue_redraw()

# ---------------------------------------------------------------- перетягування (мишка і палець)
func _input(event: InputEvent) -> void:
	if ended:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for i in range(messages.size() - 1, -1, -1):
				var m: Dictionary = messages[i]
				if _msg_rect(m).has_point(event.position):
					dragging = m
					drag_offset = m["pos"] - event.position
					get_viewport().set_input_as_handled()
					return
		elif dragging != null:
			var m: Dictionary = dragging
			dragging = null
			var center: Vector2 = m["pos"] + Vector2(MSG_W, MSG_H) / 2.0
			if center.distance_to(like_center()) < BTN_R + 26:
				judge(m, true)
			elif center.distance_to(ban_center()) < BTN_R + 26:
				judge(m, false)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging != null:
		dragging["pos"] = event.position + drag_offset
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		finish()

func finish() -> void:
	if not is_inside_tree() or get_meta("finishing", false):
		return
	set_meta("finishing", true)
	Game.end_stream(earned)

# ---------------------------------------------------------------- малювання
func _draw() -> void:
	var font := get_theme_default_font()
	# рамка «вебкамери»
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(1, 0.3, 0.6, 0.5), false, 2.0)
	# кнопки
	_big_button(like_center(), Color("2fbf5a"), preload("res://assets/icon_like.png"), "ЛАЙК",
		dragging != null and (dragging["pos"] + Vector2(MSG_W, MSG_H) / 2.0).distance_to(like_center()) < BTN_R + 26)
	_big_button(ban_center(), Color("d8343c"), preload("res://assets/icon_ban.png"), "БАН",
		dragging != null and (dragging["pos"] + Vector2(MSG_W, MSG_H) / 2.0).distance_to(ban_center()) < BTN_R + 26)
	# чат
	var cr := chat_rect()
	draw_rect(cr, Color(0.05, 0.04, 0.08, 0.72))
	draw_rect(cr, Color(1, 1, 1, 0.25), false, 1.0)
	draw_string(font, cr.position + Vector2(6, 12), "ЧАТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.6))
	for m in messages:
		if m != dragging:
			_draw_msg(m)
	if dragging != null:
		_draw_msg(dragging, true)
	for f in floaters:
		var col: Color = f["col"]
		col.a = clampf(f["t"], 0.0, 1.0)
		draw_string_outline(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, col.a))
		draw_string(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

func _big_button(c: Vector2, col: Color, icon: Texture2D, label: String, hot: bool) -> void:
	var r := BTN_R + (4.0 if hot else 0.0)
	draw_circle(c, r + 2, Color(0.05, 0.04, 0.08, 0.9))
	draw_circle(c, r, col.lightened(0.25) if hot else col)
	draw_arc(c, r - 1, 0, TAU, 48, Color(1, 1, 1, 0.9), 2.0)
	draw_texture(icon, c - Vector2(16, 20))
	var font := get_theme_default_font()
	draw_string_outline(font, c + Vector2(-14, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color.BLACK)
	draw_string(font, c + Vector2(-14, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

func _draw_msg(m: Dictionary, lifted := false) -> void:
	var r := _msg_rect(m)
	var tint: float = m["tint"]
	var base := Color(0.12, 0.11, 0.16, 0.95)
	var hue := Color(0.15, 0.75, 0.3) if m["good"] else Color(0.85, 0.18, 0.22)
	var bgc := base.lerp(hue, tint)
	if lifted:
		draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.5))
	draw_rect(r, bgc)
	draw_rect(r, Color(1, 1, 1, 0.5 if lifted else 0.18), false, 1.0)
	# нік (закарлючки кольором) і текст (закарлючки світлі)
	var x := r.position.x + 4
	for g in m["name_glyphs"]:
		_glyph(g, Vector2(x, r.position.y + 3), m["name_col"])
		x += 6
	x = r.position.x + 4
	var y := r.position.y + 13
	for g in m["glyphs"]:
		_glyph(g, Vector2(x, y), Color(0.92, 0.92, 0.95))
		x += 7
		if x > r.end.x - 8:
			break

func _glyph(pts: PackedVector2Array, at: Vector2, col: Color) -> void:
	var moved := PackedVector2Array()
	for p in pts:
		moved.append(at + p)
	draw_polyline(moved, col, 1.0)
