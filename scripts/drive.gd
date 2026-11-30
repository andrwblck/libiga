extends Control
## «В дорогу»: 8-бітна гонка, вид ззаду-згори. Дві смуги, міни на дорозі.
## ◀ ▶ (A/D, стрілки, ліва/права половина екрана) — зміна смуги. Наїхав на міну — частина вантажу пропадає.
## Їхати хвилину. Довіз — подяка від військових і додому.

const DURATION := 60.0
const SPAWN_D := 14.0          # на якій «відстані» з'являються об'єкти (1.0 — рівень машини)
const CAR_TEX := preload("res://assets/pickup_rear.png")
const WIN := Rect2(22, 15, 68, 21)  # вікно кунга на спрайті пікапа (див. tools/gen_drive.py)

var mine_tex: Texture2D = load("res://assets/mine.png")
var hog_tex: Texture2D = load("res://assets/hedgehog.png")
var tree_tex: Texture2D = load("res://assets/tree_pine.png")
var icons: Texture2D = load("res://assets/shop_items.png")
var soldiers_tex: Texture2D = load("res://assets/soldiers.png")
var thanks_bg: Texture2D = load("res://assets/thanks_bg.png")

var cargo: Array = []          # що веземо (id товарів)
var delivered_start := 0
var elapsed := 0.0
var travelled := 0.0
var speed := 5.0
var lane_target := 1.0         # -1 ліва смуга, 1 права
var lane_pos := 1.0
var objects: Array = []        # {kind, d, x}  x — у смугах (±1 — смуги, ±2.2 — узбіччя)
var mine_timer := 2.0
var side_timer := 0.0
var shake := 0.0
var flash := 0.0
var debris: Array = []
var floaters: Array = []
var state := "drive"           # drive / win / fail
var end_t := 0.0
var home_btn := Button.new()
var engine := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # сцена не «з'їдає» дотики — керування ловимо в _input
	for id in Game.car_slots:
		if id != "":
			cargo.append(id)
	delivered_start = cargo.size()
	home_btn.text = "Додому"
	home_btn.custom_minimum_size = Vector2(120, 26)
	preload("res://scripts/menu.gd")._style_button(home_btn)
	home_btn.pressed.connect(go_home)
	home_btn.hide()
	add_child(home_btn)
	# мотор замість музики
	Game.music.stop()
	var snd: AudioStreamWAV = load("res://assets/sfx/engine.wav")
	snd.loop_mode = AudioStreamWAV.LOOP_FORWARD
	snd.loop_begin = 0
	snd.loop_end = int(snd.get_length() * snd.mix_rate)
	engine.stream = snd
	engine.volume_db = -4.0
	add_child(engine)
	if Game.audio_enabled and Game.sound_on:
		engine.play()
	if Game.tutorials_enabled:
		Game.tutorial.open("drive", 0, "Поїхали!")

# ---------------------------------------------------------------- геометрія дороги
func horizon() -> float:
	return size.y * 0.36

func car_line() -> float:
	return size.y - 18.0

func road_half() -> float:
	return size.y * 0.62

func curve_x(f: float) -> float:
	var curve := sin(elapsed * 0.23) * 0.9 + sin(elapsed * 0.07) * 0.5
	return curve * pow(1.0 - clampf(f, 0.0, 1.0), 2.0) * size.x * 0.35

func project(d: float, x_lanes: float) -> Vector2:
	var f := 1.0 / d
	var y := horizon() + (car_line() - horizon()) * f
	return Vector2(size.x / 2.0 + curve_x(f) + x_lanes * road_half() * 0.5 * f, y)

# ---------------------------------------------------------------- цикл
func _process(delta: float) -> void:
	if state != "drive":
		end_t += delta
		queue_redraw()
		return
	elapsed += delta
	var p := elapsed / DURATION
	speed = lerpf(5.0, 8.5, p)
	engine.pitch_scale = lerpf(0.9, 1.35, p) + (0.05 if lane_pos != lane_target else 0.0)  # газ при перестроюванні
	travelled += speed * delta
	lane_pos = move_toward(lane_pos, lane_target, delta * 7.0)
	# міни: ніколи не в обох смугах одночасно — завжди є куди звернути
	mine_timer -= delta
	if mine_timer <= 0.0:
		mine_timer = lerpf(1.35, 0.7, p) * rng.randf_range(0.85, 1.2)
		objects.append({"kind": "mine", "d": SPAWN_D, "x": [-1.0, 1.0][rng.randi() % 2], "hit": false})
	side_timer -= delta
	if side_timer <= 0.0:
		side_timer = 0.28
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var r := rng.randf()
		var kind := "pole" if r < 0.4 else ("tree" if r < 0.85 else "hog")
		var dist := 1.45 if kind == "pole" else rng.randf_range(2.4, 3.6)
		objects.append({"kind": kind, "d": SPAWN_D, "x": side * dist, "hit": false})
	for o in objects:
		o["d"] -= speed * delta * 0.55
		if o["kind"] == "mine" and not o["hit"] and o["d"] <= 1.05 and o["d"] > 0.85:
			if absf(lane_pos - o["x"]) < 0.6:
				o["hit"] = true
				_explode()
	objects = objects.filter(func(o): return o["d"] > 0.55 and not (o["kind"] == "mine" and o["hit"]))
	for b in debris:
		b["v"] += Vector2(0, 260) * delta
		b["p"] += b["v"] * delta
		b["t"] -= delta
	debris = debris.filter(func(b): return b["t"] > 0.0)
	for fl in floaters:
		fl["t"] -= delta
		fl["p"] += Vector2(0, -20) * delta
	floaters = floaters.filter(func(fl): return fl["t"] > 0.0)
	shake = maxf(0.0, shake - delta)
	flash = maxf(0.0, flash - delta)
	if cargo.is_empty():
		_end("fail")
	elif elapsed >= DURATION:
		_end("win")
	queue_redraw()

func _explode() -> void:
	shake = 0.5
	flash = 0.25
	Game.sfx("boom")
	var lost := maxi(1, int(ceil(cargo.size() / 3.0)))
	var names := []
	for k in mini(lost, cargo.size()):
		var i := rng.randi() % cargo.size()
		names.append(Game.SHOP_ITEMS[cargo[i]]["short"])
		cargo.remove_at(i)
	var c := Vector2(size.x / 2.0 + lane_pos * road_half() * 0.5, car_line() - 50)
	for k in 18:
		debris.append({"p": c, "v": Vector2(rng.randf_range(-120, 120), rng.randf_range(-220, -60)), "t": 0.9,
			"col": [Color("ff9a30"), Color("ffe060"), Color("4a4a4a"), Color("8a8a8a")][k % 4]})
	floaters.append({"p": c + Vector2(-60, -30), "t": 1.6, "text": "Міна! Втрачено: " + ", ".join(PackedStringArray(names))})

func _end(result: String) -> void:
	state = result
	engine.stop()
	end_t = 0.0
	Game.sfx("quest" if result == "win" else "fail")
	home_btn.show()
	home_btn.position = Vector2(size.x / 2.0 - 60, size.y - 34)
	home_btn.call_deferred("grab_focus")

func go_home() -> void:
	if get_meta("leaving", false):
		return
	set_meta("leaving", true)
	Game.finish_drive(cargo if state == "win" else [])

# ---------------------------------------------------------------- керування
## Ловимо в _input — раніше за інтерфейс, щоб дотики й клавіші точно доходили.
## Клавіші: A/D або стрілки. Палець / мишка: ліва чи права половина екрана (можна тримати і вести).
func _input(event: InputEvent) -> void:
	if state != "drive" or Game.tutorial.is_open():
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		lane_target = -1.0
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		lane_target = 1.0
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed:
		_steer_to(event.position.x)
	elif event is InputEventScreenDrag:
		_steer_to(event.position.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_steer_to(event.position.x)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_steer_to(event.position.x)
	elif event.is_action_pressed("pause"):
		state = "fail"  # зійшли з маршруту — вантаж лишається в машині
		Game.finish_drive_abort()

func _steer_to(x: float) -> void:
	lane_target = -1.0 if x < get_viewport_rect().size.x / 2.0 else 1.0

# ---------------------------------------------------------------- малювання
func _draw() -> void:
	var off := Vector2(randf_range(-4, 4), randf_range(-4, 4)) if shake > 0.0 else Vector2.ZERO
	draw_set_transform(off)
	_draw_world()
	for o in _sorted_objects():
		_draw_object(o)
	_draw_car()
	for b in debris:
		draw_rect(Rect2(b["p"], Vector2(3, 3)), b["col"])
	draw_set_transform(Vector2.ZERO)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.8, 0.5, flash * 2.0))
	_draw_hud()
	if state == "win":
		_draw_thanks()
	elif state == "fail":
		_draw_fail()

func _sorted_objects() -> Array:
	var arr := objects.duplicate()
	arr.sort_custom(func(a, b): return a["d"] > b["d"])
	return arr

## Сільська зимова дорога без мерехтіння: рівні кольори, ледь помітні латки асфальту,
## узбіччя з утоптаного снігу. Швидкість видно по розмітці, віхах і об'єктах на узбіччі.
func _draw_world() -> void:
	var hz := horizon()
	for i in 12:  # небо
		draw_rect(Rect2(0, hz * i / 12.0, size.x, hz / 12.0 + 1), Color("8fa8cc").lerp(Color("e4d6cc"), i / 11.0))
	draw_circle(Vector2(size.x * 0.78, hz * 0.45), 14, Color(1, 0.93, 0.8, 0.8))  # низьке зимове сонце
	var pan := curve_x(0.0)
	_hills(hz, pan * 0.15, 26.0, 0.011, Color("aab8cf"))   # дальні пагорби
	_village(hz, pan * 0.25)
	_hills(hz, pan * 0.35, 14.0, 0.023, Color("c9d4e4"))   # ближчі пагорби
	var cl := car_line()
	var y := hz
	draw_rect(Rect2(0, hz, size.x, size.y - hz), Color("e9eef5"))  # поле під снігом (рівний колір)
	while y < size.y:
		var f := (y - hz + 0.5) / (cl - hz)
		var d := 1.0 / maxf(f, 0.001)
		var cx := size.x / 2.0 + curve_x(f)
		var half := road_half() * f
		var shoulder := half * 0.16
		# ледь помітні латки асфальту: великий крок і контраст у кілька відтінків — не рябить
		var patch := int(floor(d * 0.5 + travelled * 0.5)) % 3
		var asphalt: Color = [Color("5d5f66"), Color("595b62"), Color("60626a")][patch]
		draw_rect(Rect2(cx - half - shoulder, y, (half + shoulder) * 2, 2), Color("b9c0cb"))  # утоптаний сніг
		draw_rect(Rect2(cx - half, y, half * 2, 2), asphalt)
		# розділова: штрихи довші, на горизонті згасають (без мерехтіння вдалині)
		var dash := fmod(d * 1.1 + travelled * 1.1, 1.0) < 0.45
		if dash and f > 0.12:
			var a := clampf((f - 0.12) / 0.3, 0.0, 1.0)
			draw_rect(Rect2(cx - maxf(1.0, 3.0 * f), y, maxf(2.0, 6.0 * f), 2), Color(0.95, 0.94, 0.86, a))
		y += 2.0

func _hills(hz: float, shift: float, height: float, freq: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, hz)])
	var x := 0.0
	while x <= size.x + 8:
		var xx := x + shift
		pts.append(Vector2(x, hz - height * (0.55 + 0.45 * sin(xx * freq) * sin(xx * freq * 0.37 + 1.3))))
		x += 8.0
	pts.append(Vector2(size.x, hz))
	draw_colored_polygon(pts, col)

func _village(hz: float, shift: float) -> void:
	for k in 9:  # хатки з теплими вікнами на горизонті
		var x := fposmod(k * 71.0 + 30.0 - shift, size.x + 80.0) - 40.0
		var w := 14.0 + (k % 3) * 4.0
		var base := hz - 4.0
		draw_rect(Rect2(x, base - 8, w, 8), Color("8c7f86"))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 2, base - 8), Vector2(x + w / 2.0, base - 15), Vector2(x + w + 2, base - 8)]), Color("f2f4f8"))
		draw_rect(Rect2(x + 3, base - 6, 3, 3), Color("ffd27a"))
		if k % 2 == 0:
			draw_rect(Rect2(x + w - 6, base - 6, 3, 3), Color("ffd27a"))

func _draw_object(o: Dictionary) -> void:
	var p := project(o["d"], o["x"])
	var f: float = 1.0 / o["d"]
	var tex: Texture2D
	var base := 1.0
	match o["kind"]:
		"mine":
			tex = mine_tex
			base = 1.7
		"hog":
			tex = hog_tex
			base = 1.9
		"pole":  # снігова віха: білий стовпчик з чорною смужкою
			var h := 26.0 * f
			var w := maxf(1.0, 4.0 * f)
			draw_rect(Rect2(p - Vector2(w / 2.0, h), Vector2(w, h)), Color("f4f4f4"))
			draw_rect(Rect2(p - Vector2(w / 2.0, h * 0.8), Vector2(w, h * 0.15)), Color("202024"))
			return
		_:
			tex = tree_tex
			base = 0.9
	var sz: Vector2 = tex.get_size() * base * f
	if sz.x < 1.0:
		return
	draw_texture_rect(tex, Rect2(p - Vector2(sz.x / 2.0, sz.y), sz), false)

func _draw_car() -> void:
	var k := size.y / 270.0 * 1.25
	var bob := 1.0 if int(travelled * 6.0) % 2 == 0 else 0.0
	var csz := CAR_TEX.get_size() * k
	var pos := Vector2(size.x / 2.0 + lane_pos * road_half() * 0.5 - csz.x / 2.0, car_line() - csz.y + 8 - bob)
	# вантаж за склом кунга
	var win := Rect2(pos + WIN.position * k, WIN.size * k)
	draw_rect(win, Color("3a4256"))
	var cell := 12.0 * k
	var cols := int(win.size.x / (cell + 1))
	for i in cargo.size():
		var r := i / cols
		var c := i % cols
		if r > 1:
			break
		var ic := Rect2(win.position + Vector2(2 + c * (cell + 1), 2 + r * (cell * 0.75)), Vector2(cell, cell))
		draw_texture_rect_region(icons, ic, Rect2(Game.SHOP_ITEMS[cargo[i]]["icon"] * 24, 0, 24, 24))
	draw_rect(win, Color(0.6, 0.8, 1.0, 0.16))                                     # скло
	draw_line(win.position + Vector2(win.size.x * 0.15, 0), win.position + Vector2(win.size.x * 0.35, win.size.y), Color(1, 1, 1, 0.25), 2.0)
	draw_texture_rect(CAR_TEX, Rect2(pos, csz), false)

func _draw_hud() -> void:
	var font := get_theme_default_font()
	var w := size.x - 40
	draw_rect(Rect2(20, 8, w, 10), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(20, 8, w * clampf(elapsed / DURATION, 0.0, 1.0), 10), Color("fbe14a"))
	draw_rect(Rect2(20, 8, w, 10), Color.WHITE, false, 1.0)
	var left := maxi(0, int(ceil(DURATION - elapsed)))
	var txt := "До позицій: %d с    Вантаж: %d / %d" % [left, cargo.size(), delivered_start]
	draw_string_outline(font, Vector2(22, 32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
	draw_string(font, Vector2(22, 32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	if state == "drive":  # підказки-стрілки для пальців
		for side in [-1, 1]:
			var c := Vector2(size.x / 2.0 + side * (size.x / 2.0 - 34), size.y - 34)
			draw_circle(c, 20, Color(0.05, 0.04, 0.08, 0.35))
			draw_arc(c, 20, 0, TAU, 32, Color(1, 1, 1, 0.6), 1.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(side * 9, 0), c + Vector2(-side * 6, -9), c + Vector2(-side * 6, 9)]), Color(1, 1, 1, 0.8))
	for fl in floaters:
		draw_string_outline(font, fl["p"], fl["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		draw_string(font, fl["p"], fl["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ff8060"))

func _draw_thanks() -> void:
	var font := get_theme_default_font()
	var k := maxf(size.x / 480.0, size.y / 270.0)
	draw_texture_rect(thanks_bg, Rect2((size - Vector2(480, 270) * k) / 2.0, Vector2(480, 270) * k), false)
	var lines := ["Дякуємо, брате!", "Це саме те, що треба!", "Слава Україні!"]
	for i in 3:
		var bob := sin(end_t * 4.0 + i) * 2.0 if i != 1 else 0.0
		var pos := Vector2(size.x / 2.0 - 165 + i * 115, size.y * 0.30 + bob)
		draw_texture_rect_region(soldiers_tex, Rect2(pos, Vector2(88, 148)), Rect2(i * 44, 0, 44, 74))
		var bubble := Rect2(pos + Vector2(-14, -28), Vector2(118, 20))
		if end_t > 0.4 + i * 0.5:
			draw_rect(bubble, Color(1, 1, 1, 0.92))
			draw_rect(bubble, Color(0.1, 0.1, 0.1), false, 1.0)
			draw_string(font, bubble.position + Vector2(5, 14), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 110, 10, Color(0.1, 0.1, 0.15))
	var title := "Вантаж доставлено! Довезено %d з %d" % [cargo.size(), delivered_start]
	draw_string_outline(font, Vector2(20, 26), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
	draw_string(font, Vector2(20, 26), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fbe14a"))
	for i in cargo.size():  # що довезли
		draw_texture_rect_region(icons, Rect2(Vector2(20 + (i % 16) * 26, 34 + (i / 16) * 26), Vector2(24, 24)),
			Rect2(Game.SHOP_ITEMS[cargo[i]]["icon"] * 24, 0, 24, 24))

func _draw_fail() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	var t := "Вантаж знищено... Наступного разу пощастить."
	draw_string_outline(font, Vector2(size.x / 2.0 - 150, size.y / 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color.BLACK)
	draw_string(font, Vector2(size.x / 2.0 - 150, size.y / 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ff8060"))
