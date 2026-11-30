extends Control
## Стрім: вид з веб-камери. У чаті справа йдуть коментарі-закарлючки на зеленуватому (нормальний)
## або червонуватому (токсичний) тлі. Перетягни коментар на 👍 ЛАЙК або 🔨 БАН.
## Правильно — гроші на банку (і серія множить), помилка — мінус репутація. Репутація 0 — стрім закрили.

const MSG_H := 22.0
const CHAT_GAP := 4.0
const LIFETIME := 9.0           # скільки повідомлення живе в чаті
const LIKE_COINS := 150   # гривень на банку за правильний лайк
const BAN_COINS := 200    # … за правильний бан
const WRONG_REP := 10
const MISSED_TOXIC_REP := 4

# Сцена — шари кімнати 480x268 (tools/gen_stream_room.py). Координати нижче — у пікселях цієї картинки.
const STAGE := Vector2(480, 268)
const TORSO_RECT := Rect2(183, 173, 125, 41)   # де лежить вирізаний тулуб
const HEAD_RECT := Rect2(204, 105, 82, 77)     # де лежить вирізана голова
const NECK := Vector2(244, 178)                # голова обертається навколо шиї
const DOG_FEET := Vector2(334, 232)
const LIKE_AT := Vector2(103, 236)             # зелена позначка на референсі
const BAN_AT := Vector2(102, 160)              # червона позначка
const CHAT_AT := Rect2(355, 88, 108, 178)      # зелена рамка (монітор)

var stage := Node2D.new()
var bg := Sprite2D.new()
var torso := Sprite2D.new()
var head := Sprite2D.new()
var dog := Sprite2D.new()
# анімація стрімера: таймери реакцій (скільки ще триває), без твінів
var nod := 0.0
var shake_rot := 0.0
var hop := 0.0
var nod_t := 0.0
var shake_t := 0.0
var hop_t := 0.0
const NOD_TIME := 0.4
const SHAKE_TIME := 0.5
const HOP_TIME := 0.35
var dog_bark := 0.0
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
	stage.show_behind_parent = true  # шари кімнати — під інтерфейсом, який малює _draw
	add_child(stage)
	for sp in [bg, torso, head, dog]:
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stage.add_child(sp)
	bg.texture = load("res://assets/stream_bg.png")
	torso.texture = load("res://assets/stream_torso.png")
	torso.offset = Vector2(-TORSO_RECT.size.x / 2.0, -TORSO_RECT.size.y)  # дихає від стола вгору
	head.texture = load("res://assets/stream_head.png")
	head.offset = HEAD_RECT.position - NECK
	dog.texture = load("res://assets/dog.png")
	dog.hframes = 12
	dog.centered = true
	dog.offset = Vector2(0, -16)
	dog.scale = Vector2(1.7, 1.7)
	dog.flip_h = true  # дивиться на стрімера
	dog.position = DOG_FEET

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
	# перед кожним ефіром — інструкція (гра на паузі, коментарі не йдуть, поки не натиснеш «Почати стрім»)
	if Game.tutorials_enabled:
		var first: bool = not Game.tutorials_seen.get("stream", false)
		Game.tutorials_seen["stream"] = true
		Game._save_settings()
		Game.tutorial.open("stream", 0 if first else 1, "Почати стрім")

func _layout() -> void:
	var sz := get_viewport_rect().size
	var k := maxf(sz.x / STAGE.x, sz.y / STAGE.y)  # заповнюємо екран без смуг
	stage.scale = Vector2(k, k)
	stage.position = (sz - STAGE * k) / 2.0

func to_screen(p: Vector2) -> Vector2:
	return stage.position + p * stage.scale.x

func _style(l: Label, size: int, col: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("18141c"))
	l.add_theme_constant_override("outline_size", 4)

# ---------------------------------------------------------------- геометрія
func chat_rect() -> Rect2:
	var sz := get_viewport_rect().size
	var r := Rect2(to_screen(CHAT_AT.position), CHAT_AT.size * stage.scale.x)
	r = r.intersection(Rect2(Vector2(4, 4), sz - Vector2(8, 8)))
	if r.size.x < 110 or r.size.y < 120:
		# монітор вилазить за край екрана (вузький/квадратний екран) — звичайна панель праворуч
		r = Rect2(sz.x - 134, 6, 128, sz.y - 12)
	return r

func msg_w() -> float:
	return chat_rect().size.x - 8.0

func _clamp_btn(p: Vector2) -> Vector2:
	var sz := get_viewport_rect().size
	return p.clamp(Vector2(BTN_R + 4, BTN_R + 4), sz - Vector2(BTN_R + 4, BTN_R + 16))

func like_center() -> Vector2:
	return _clamp_btn(to_screen(LIKE_AT))

func ban_center() -> Vector2:
	return _clamp_btn(to_screen(BAN_AT))

const BTN_R := 28.0

func _msg_rect(m: Dictionary) -> Rect2:
	return Rect2(m["pos"], Vector2(msg_w(), MSG_H))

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
		"pos": Vector2(chat_rect().position.x + 4, chat_rect().end.y),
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
		Game.add_bank(coins)
		earned += coins
		Game.reputation = mini(100, Game.reputation + 1)
		viewers += rng.randi_range(1, 3)
		Game.sfx("coin")
		_react_good()
		_float("+%d грн" % coins + (" x%d" % mult if mult > 1 else ""), at, Color("7ee05a"))
	else:
		combo = 0
		Game.reputation = maxi(0, Game.reputation - WRONG_REP)
		viewers = maxi(3, viewers - rng.randi_range(2, 5))
		shake = 0.35
		Game.sfx("fail")
		_react_bad()
		_float("-%d реп" % WRONG_REP, at, Color("ff5050"))
		_check_reputation()

## Стрімер — персонаж: киває на правильне, мотає головою на помилку, на серії підстрибує
func _react_good() -> void:
	nod_t = NOD_TIME
	if combo > 0 and combo % 5 == 0:
		hop_t = HOP_TIME

func _react_bad() -> void:
	shake_t = SHAKE_TIME

func _animate_hero(delta: float = 0.0) -> void:
	nod_t = maxf(0.0, nod_t - delta)
	shake_t = maxf(0.0, shake_t - delta)
	hop_t = maxf(0.0, hop_t - delta)
	nod = absf(sin((NOD_TIME - nod_t) / NOD_TIME * TAU)) * 3.0 if nod_t > 0.0 else 0.0   # два кивки
	shake_rot = sin((SHAKE_TIME - shake_t) * 38.0) * 0.14 * (shake_t / SHAKE_TIME)        # мотає головою, затухає
	hop = sin((HOP_TIME - hop_t) / HOP_TIME * PI) * 7.0 if hop_t > 0.0 else 0.0           # підстрибує
	var breath := sin(elapsed * 2.2)
	torso.position = Vector2(TORSO_RECT.position.x + TORSO_RECT.size.x / 2.0, TORSO_RECT.end.y - hop * 0.5)
	torso.scale.y = 1.0 + breath * 0.015
	head.position = NECK + Vector2(0, -breath * 0.7 - hop + nod)
	head.rotation = sin(elapsed * 1.1) * 0.03 + shake_rot
	# пес: сидить і дихає; на донат — гавкає
	if dog_bark > 0.0:
		dog.frame = 9 + mini(2, int((0.8 - dog_bark) * 4.0))
	else:
		dog.frame = 7 + int(elapsed * 1.5) % 2

func _check_reputation() -> void:
	if Game.reputation <= 0 and not ended:
		ended = true
		popup_label.text = "Стрім заблоковано!\nРепутація впала до нуля.\nЗібрано: %s" % Game.money(earned)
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
		var d := rng.randi_range(5, 30) * 100
		Game.add_bank(d)
		earned += d
		Game.sfx("quest")
		Game.sfx("bark")
		dog_bark = 0.8
		_toast("ДОНАТ %s на банку!" % Game.money(d))
	# повідомлення пливуть угору; найстаріші — зверху
	var target_y := chat_rect().end.y - MSG_H - 4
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
		if m != dragging and (m["pos"].y < chat_rect().position.y + 12 or m["age"] > LIFETIME):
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
	dog_bark = maxf(0.0, dog_bark - delta)
	_animate_hero(delta)
	hud.text = "LIVE   глядачі: %d   банка: %s (+%s)\nрепутація: %d   серія: %d" % [viewers, Game.money(Game.bank), Game.money(earned), Game.reputation, combo]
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
			var center: Vector2 = m["pos"] + Vector2(msg_w(), MSG_H) / 2.0
			if center.distance_to(like_center()) < BTN_R + 26:
				judge(m, true)
			elif center.distance_to(ban_center()) < BTN_R + 26:
				judge(m, false)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging != null:
		dragging["pos"] = event.position + drag_offset
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not Game.tutorial.is_open():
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
		dragging != null and (dragging["pos"] + Vector2(msg_w(), MSG_H) / 2.0).distance_to(like_center()) < BTN_R + 26)
	_big_button(ban_center(), Color("d8343c"), preload("res://assets/icon_ban.png"), "БАН",
		dragging != null and (dragging["pos"] + Vector2(msg_w(), MSG_H) / 2.0).distance_to(ban_center()) < BTN_R + 26)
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
