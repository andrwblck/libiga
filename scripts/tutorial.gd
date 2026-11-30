extends CanvasLayer
## Інструкції до міні-ігор: вікно з анімованою демонстрацією і кроками.
## Гра на паузі, поки вікно відкрите. Живе в автолоуді Game (Game.tutorial).

signal closed(id: String)

var T_PLAYER: Texture2D = load("res://assets/player.png")
var T_BOBBER: Texture2D = load("res://assets/bobber.png")
var T_FISH: Texture2D = load("res://assets/fish.png")
var T_SOIL: Texture2D = load("res://assets/soil.png")
var T_CROPS: Texture2D = load("res://assets/crops.png")
var T_SEEDS: Texture2D = load("res://assets/seeds.png")
var T_PRODUCE: Texture2D = load("res://assets/produce.png")
var T_HOE: Texture2D = load("res://assets/hoe.png")
var T_CAN: Texture2D = load("res://assets/can.png")
var T_SPRAY: Texture2D = load("res://assets/spray.png")
var T_WEEDS: Texture2D = load("res://assets/weeds.png")
var T_PEST: Texture2D = load("res://assets/pest.png")
var T_MOUSE: Texture2D = load("res://assets/mouse.png")
var T_JAR: Texture2D = load("res://assets/jar.png")
var T_COIN: Texture2D = load("res://assets/coin.png")
var T_LIKE: Texture2D = load("res://assets/icon_like.png")
var T_BAN: Texture2D = load("res://assets/icon_ban.png")
const Menu := preload("res://scripts/menu.gd")

## Сторінки інструкцій: заголовок, текст, яку анімацію показати
const PAGES := {
	"fishing": [
		{"title": "Риболовля · закид", "demo": "cast",
			"text": "Підійди до води (ополонка посеред ставка) і натисни E. Герой закине вудку — поплавок полетить у воду."},
		{"title": "Риболовля · підсічка", "demo": "bite",
			"text": "Чекай. Коли поплавок смикнеться і над головою з'явиться «!» — швидко тисни E. Не встиг — риба зірвалась."},
		{"title": "Риболовля · виважування", "demo": "reel",
			"text": "ТРИМАЙ E — зелена зона йде вгору, відпусти — падає. Тримай рибу в зоні: шкала праворуч наповнюється. Повна — риба твоя! Щука й сом смикаються сильніше."},
	],
	"farm": [
		{"title": "Город · догляд", "demo": "farm",
			"text": "Стань перед лункою і тисни E — гра сама обере дію: скопати → посадити → полити → зібрати. Q — вибрати насіння. Воду набирай у бочці."},
		{"title": "Город · ріст і шкідники", "demo": "pests",
			"text": "Росте тільки полите — одна стадія за ніч (спати — біля дверей хати з 18:00). Вночі може вилізти бур'ян чи колорадський жук: E — прополоти / обприскати, інакше не росте."},
		{"title": "Город · урожай", "demo": "sell",
			"text": "Достигле збирай E. Урожай купує і насіння продає Баба Галя біля хвіртки."},
	],
	"mice": [
		{"title": "Миші-злодюжки", "demo": "mice",
			"text": "Миші вилазять з нір і крадуть урожай. Кидай банку: ПРОБІЛ (на телефоні — КИНУТИ). Влучив — вкрадене повертається і випадає монета. Від героя миші тікають — цілься здалеку."},
	],
	"drive": [
		{"title": "В дорогу · довези вантаж", "demo": "drive",
			"text": "Ліво / право (A/D, стрілки або торкнись лівої / правої половини екрана) — зміна смуги. Об'їжджай міни: наїхав — частина вантажу пропаде (його видно крізь скло кузова). Їхати хвилину, швидкість росте. Довези — і наші скажуть дякую!"},
	],
	"stream": [
		{"title": "Стрім · модерація чату", "demo": "stream",
			"text": "Хапай коментар у чаті й ПЕРЕТЯГУЙ: зеленуватий (нормальний) — на ЛАЙК, червонуватий (токсичний) — на БАН."},
		{"title": "Стрім · будь уважним", "demo": "speed",
			"text": "Правильно — гроші на банку (серія множить). Помилка чи пропущений токсик — мінус репутація. ШВИДКІСТЬ РОСТЕ: коментарів більшає, а кольори блідішають. Репутація 0 — стрім закриють."},
	],
}

var panel := PanelContainer.new()
var title := Label.new()
var demo := Control.new()
var text := Label.new()
var page_lbl := Label.new()
var back_btn := Button.new()
var next_btn := Button.new()
var current := ""
var pages: Array = []
var page := 0
var t := 0.0
var finish_text := "Зрозуміло"

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", Menu.panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	Menu._style(title, 13, Color("fbe14a"), 4)
	v.add_child(title)
	demo.custom_minimum_size = Vector2(320, 96)
	demo.clip_contents = true
	demo.draw.connect(_draw_demo)
	v.add_child(demo)
	text.custom_minimum_size = Vector2(320, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Menu._style(text, 10, Color.WHITE, 3)
	v.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	back_btn.text = "Назад"
	next_btn.text = "Далі"
	for b in [back_btn, next_btn]:
		b.custom_minimum_size = Vector2(96, 22)
		Menu._style_button(b)
		b.add_theme_font_size_override("font_size", 11)
	page_lbl.custom_minimum_size = Vector2(110, 0)
	page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu._style(page_lbl, 10, Color("c8c0d0"), 3)
	row.add_child(back_btn)
	row.add_child(page_lbl)
	row.add_child(next_btn)
	v.add_child(row)
	panel.add_child(v)
	add_child(panel)
	back_btn.pressed.connect(_on_back)
	next_btn.pressed.connect(_on_next)
	hide()

func is_open() -> bool:
	return visible

## Показати інструкцію. only_first — скільки сторінок (0 — всі). finish — текст останньої кнопки.
func open(id: String, only_first := 0, finish := "Зрозуміло") -> void:
	current = id
	pages = PAGES[id]
	if only_first > 0:
		pages = pages.slice(0, only_first)
	finish_text = finish
	page = 0
	t = 0.0
	get_tree().paused = true
	show()
	_refresh()
	Game.sfx("talk")

func close() -> void:
	hide()
	get_tree().paused = false
	Game.sfx("click")
	closed.emit(current)

func _on_back() -> void:
	page = maxi(0, page - 1)
	t = 0.0
	_refresh()
	Game.sfx("click")

func _on_next() -> void:
	if page >= pages.size() - 1:
		close()
		return
	page += 1
	t = 0.0
	_refresh()
	Game.sfx("click")

func _refresh() -> void:
	var p: Dictionary = pages[page]
	title.text = p["title"]
	text.text = p["text"]
	page_lbl.text = "%d / %d" % [page + 1, pages.size()] if pages.size() > 1 else ""
	back_btn.visible = page > 0
	next_btn.text = finish_text if page == pages.size() - 1 else "Далі"
	var s := get_viewport().get_visible_rect().size
	panel.reset_size()
	panel.position = ((s - panel.get_combined_minimum_size()) / 2.0).round()
	next_btn.call_deferred("grab_focus")

func _process(delta: float) -> void:
	if visible:
		t += delta
		demo.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		get_viewport().set_input_as_handled()
		_on_next()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()

# ---------------------------------------------------------------- анімовані демонстрації
func _region(tex: Texture2D, src: Rect2, dst: Rect2, mod := Color.WHITE) -> void:
	demo.draw_texture_rect_region(tex, dst, src, mod)

func _key(at: Vector2, label: String, lit: bool) -> void:
	var r := Rect2(at - Vector2(8, 8), Vector2(16, 16))
	demo.draw_rect(r, Color("fbe14a") if lit else Color(0.2, 0.18, 0.28))
	demo.draw_rect(r, Color.WHITE, false, 1.0)
	demo.draw_string(demo.get_theme_default_font(), at + Vector2(-4, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK if lit else Color.WHITE)

func _hand(at: Vector2, grab: bool) -> void:
	var pts := PackedVector2Array([at, at + Vector2(0, 12), at + Vector2(3, 9), at + Vector2(6, 14), at + Vector2(8, 13), at + Vector2(5, 8), at + Vector2(9, 8)])
	demo.draw_colored_polygon(pts, Color(1, 1, 1, 0.95) if not grab else Color(1, 0.95, 0.6))
	demo.draw_polyline(pts + PackedVector2Array([at]), Color.BLACK, 1.0)

func _hero(at: Vector2, frame: int, flip := false) -> void:
	var src := Rect2(frame * 48, 0, 48, 64)
	var dst := Rect2(at - Vector2(24, 60), Vector2(48, 64))
	if flip:
		dst = Rect2(at + Vector2(24, -60), Vector2(-48, 64))
	_region(T_PLAYER, src, dst)

func _arrow(a: Vector2, b: Vector2, col := Color("fbe14a")) -> void:
	demo.draw_line(a, b, col, 2.0)
	var d := (b - a).normalized()
	demo.draw_colored_polygon(PackedVector2Array([b, b - d * 6 + d.orthogonal() * 4, b - d * 6 - d.orthogonal() * 4]), col)

func _draw_demo() -> void:
	var w := demo.size
	demo.draw_rect(Rect2(Vector2.ZERO, w), Color(0.13, 0.15, 0.2))
	var which: String = pages[page]["demo"] if not pages.is_empty() else ""
	match which:
		"cast", "bite": _demo_fishing(pages[page]["demo"] == "bite")
		"reel": _demo_reel()
		"farm": _demo_farm()
		"pests": _demo_pests()
		"sell": _demo_sell()
		"mice": _demo_mice()
		"stream": _demo_stream()
		"speed": _demo_speed()
		"drive": _demo_drive()
	demo.draw_rect(Rect2(Vector2.ZERO, w), Color(1, 1, 1, 0.3), false, 1.0)

func _water_scene() -> void:
	demo.draw_rect(Rect2(0, 0, 150, 96), Color("dfe8f4"))      # сніг
	demo.draw_rect(Rect2(150, 0, 170, 96), Color("9fd0e6"))    # крига
	demo.draw_circle(Vector2(250, 62), 46, Color("2c5f86"))    # ополонка
	demo.draw_arc(Vector2(250, 62), 46, 0, TAU, 40, Color("e8f6ff"), 2.0)

func _demo_fishing(bite: bool) -> void:
	_water_scene()
	var hero := Vector2(110, 92)
	_hero(hero, 0)
	var tip := Vector2(140, 36)
	demo.draw_line(hero + Vector2(9, -18), tip, Color("2c2c36"), 2.0)  # вудка
	var spot := Vector2(240, 62)
	var bob := spot
	if not bite:
		var cyc := fmod(t, 2.6)
		_key(hero + Vector2(0, -74), "E", cyc < 0.4)
		var p := clampf((cyc - 0.4) / 0.8, 0.0, 1.0)
		bob = tip.lerp(spot, p) - Vector2(0, sin(p * PI) * 34.0)
		if p >= 1.0:
			bob = spot + Vector2(0, sin(t * 4.0))
	else:
		var cyc := fmod(t, 2.8)
		var biting := cyc > 1.4
		bob = spot + (Vector2(sin(t * 30.0) * 1.5, 4) if biting else Vector2(0, sin(t * 3.0)))
		if biting:
			demo.draw_string(demo.get_theme_default_font(), hero + Vector2(-4, -64), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffe04a"))
			_key(hero + Vector2(26, -60), "E", int(t * 6.0) % 2 == 0)
	demo.draw_line(tip, bob, Color(1, 1, 1, 0.8), 1.0)
	_region(T_BOBBER, Rect2(0, 0, 8, 12), Rect2(bob - Vector2(4, 6), Vector2(8, 12)))

func _demo_reel() -> void:
	var x0 := 150.0
	var h := 84.0
	for i in 8:
		demo.draw_rect(Rect2(x0, 6 + h * i / 8.0, 22, h / 8.0 + 1), Color("3c7aa0").lerp(Color("1e4060"), i / 7.0))
	var fish_y := 40.0 + sin(t * 1.6) * 28.0
	var zone_y := 40.0 + sin((t - 0.35) * 1.6) * 28.0
	var going_up := cos((t - 0.35) * 1.6) < 0.0
	demo.draw_rect(Rect2(x0 - 2, 6 + zone_y - 8, 26, 28), Color(0.45, 0.95, 0.45, 0.45))
	demo.draw_rect(Rect2(x0 - 2, 6 + zone_y - 8, 26, 28), Color("aaff9a"), false, 1.0)
	_region(T_FISH, Rect2(0, 0, 32, 16), Rect2(x0 - 1, 6 + fish_y, 24, 12), Color(0.08, 0.1, 0.16))
	var prog := fmod(t, 5.0) / 5.0
	demo.draw_rect(Rect2(x0 + 28, 6, 7, h), Color(0.15, 0.13, 0.2))
	demo.draw_rect(Rect2(x0 + 28, 6 + h * (1 - prog), 7, h * prog), Color("e0503c").lerp(Color("7ee05a"), prog))
	var font := demo.get_theme_default_font()
	_key(Vector2(70, 40), "E", going_up)
	demo.draw_string(font, Vector2(30, 64), "тримай — вгору" if going_up else "відпусти — вниз", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fbe14a") if going_up else Color("c8c0d0"))
	_arrow(Vector2(120, 50), Vector2(144, 50 + (-10 if going_up else 10)))
	demo.draw_string(font, Vector2(196, 50), "шкала улову", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("c8c0d0"))
	_arrow(Vector2(232, 54), Vector2(188, 70), Color("7ee05a"))

func _soil(at: Vector2, kind: int) -> void:
	_region(T_SOIL, Rect2(kind * 32, 0, 32, 32), Rect2(at - Vector2(16, 16), Vector2(32, 32)))

func _crop(at: Vector2, row: int, stage: int) -> void:
	_region(T_CROPS, Rect2(stage * 32, row * 44, 32, 44), Rect2(at - Vector2(16, 34), Vector2(32, 44)))

func _demo_farm() -> void:
	var steps := ["скопати", "посадити", "полити", "росте", "зібрати"]
	var cur := int(t / 1.1) % steps.size()
	var font := demo.get_theme_default_font()
	for i in steps.size():
		var c := Vector2(36 + i * 62, 50)
		_soil(c, 0 if i == 0 else (2 if i in [2, 3] else 1))
		match i:
			0: _region(T_HOE, Rect2(0, 0, 10, 32), Rect2(c + Vector2(6, -30), Vector2(10, 32)))
			1:
				_region(T_SEEDS, Rect2(16, 0, 16, 16), Rect2(c + Vector2(4, -26), Vector2(16, 16)))
				_crop(c + Vector2(0, 10), 1, 0)
			2:
				_crop(c + Vector2(0, 10), 1, 0)
				_region(T_CAN, Rect2(0, 0, 22, 18), Rect2(c + Vector2(-2, -34), Vector2(22, 18)))
			3: _crop(c + Vector2(0, 10), 1, 2)
			4:
				_crop(c + Vector2(0, 10), 1, 3)
				_region(T_PRODUCE, Rect2(16, 0, 16, 16), Rect2(c + Vector2(6, -34), Vector2(16, 16)))
		if i < steps.size() - 1:
			_arrow(c + Vector2(20, 0), c + Vector2(40, 0), Color(1, 1, 1, 0.5))
		var lit := i == cur
		if lit:
			demo.draw_rect(Rect2(c - Vector2(19, 19), Vector2(38, 38)), Color("fbe14a"), false, 2.0)
		demo.draw_string(font, c + Vector2(-24, 34), steps[i], HORIZONTAL_ALIGNMENT_LEFT, 52, 9, Color("fbe14a") if lit else Color("c8c0d0"))
	_key(Vector2(300, 12), "E", int(t / 1.1) != int((t - 0.15) / 1.1))

func _demo_pests() -> void:
	var font := demo.get_theme_default_font()
	var cyc := fmod(t, 3.0)
	var a := Vector2(80, 54)
	_soil(a, 1)
	_crop(a + Vector2(0, 10), 4, 2)
	if cyc < 1.5:
		_region(T_WEEDS, Rect2(0, 0, 32, 44), Rect2(a - Vector2(16, 24), Vector2(32, 44)))
	else:
		demo.draw_string(font, a + Vector2(-14, -30), "чисто!", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("7ee05a"))
	demo.draw_string(font, a + Vector2(-26, 38), "бур'ян: E", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	var b := Vector2(230, 54)
	_soil(b, 1)
	_crop(b + Vector2(0, 10), 3, 2)
	if cyc < 1.5:
		_region(T_PEST, Rect2(0, 0, 32, 44), Rect2(b - Vector2(16, 24), Vector2(32, 44)))
	else:
		for k in 6:
			demo.draw_circle(b + Vector2(18 + k * 3, -10 + sin(t * 9 + k) * 4), 1.5, Color(1, 1, 1, 0.8))
	_region(T_SPRAY, Rect2(0, 0, 12, 20), Rect2(b + Vector2(20, -12), Vector2(12, 20)))
	demo.draw_string(font, b + Vector2(-34, 38), "колорад: E", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	demo.draw_string(font, Vector2(118, 14), "не росте, поки є!", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("ff8080"))

func _demo_sell() -> void:
	var font := demo.get_theme_default_font()
	var c := Vector2(60, 56)
	_soil(c, 1)
	_crop(c + Vector2(0, 10), 3, 3)
	_arrow(Vector2(90, 50), Vector2(140, 50))
	for k in 3:
		_region(T_PRODUCE, Rect2(48, 0, 16, 16), Rect2(Vector2(150 + k * 18, 42), Vector2(16, 16)))
	_arrow(Vector2(210, 50), Vector2(250, 50))
	_region(T_COIN, Rect2(0, 0, 14, 14), Rect2(Vector2(262, 30 - absf(sin(t * 3.0)) * 6), Vector2(20, 20)))
	demo.draw_string(font, Vector2(244, 80), "Баба Галя", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fbe14a"))

func _demo_mice() -> void:
	demo.draw_rect(Rect2(0, 0, 320, 96), Color("dfe8f4"))
	var plot := Vector2(250, 60)
	_soil(plot, 1)
	_crop(plot + Vector2(0, 10), 1, 3)
	var cyc := fmod(t, 3.2)
	var hero := Vector2(60, 90)
	_hero(hero, 18 if cyc > 1.2 and cyc < 1.5 else 10)
	var mouse_x := lerpf(320.0, 230.0, clampf(cyc / 1.4, 0.0, 1.0))
	var hit := cyc > 1.9
	if not hit:
		_region(T_MOUSE, Rect2((int(t * 12.0) % 2) * 24, 0, 24, 16), Rect2(Vector2(mouse_x + 12, 64), Vector2(-24, 16)))
		if cyc > 1.2:
			var p := clampf((cyc - 1.2) / 0.7, 0.0, 1.0)
			var jar := Vector2(80, 66).lerp(Vector2(232, 72), p) - Vector2(0, sin(p * PI) * 24)
			_region(T_JAR, Rect2(0, 0, 10, 13), Rect2(jar - Vector2(5, 6), Vector2(10, 13)))
	else:
		for k in 8:
			var a := k * TAU / 8.0
			demo.draw_circle(Vector2(232, 72) + Vector2(cos(a), sin(a)) * (cyc - 1.9) * 40.0, 1.5, Color(0.8, 0.95, 1.0))
		_region(T_COIN, Rect2(0, 0, 14, 14), Rect2(Vector2(226, 40 - (cyc - 1.9) * 10), Vector2(14, 14)))
	_key(hero + Vector2(-34, -40), "_", cyc > 1.0 and cyc < 1.3)

func _chat_msg(r: Rect2, good: bool, tint := 0.65) -> void:
	var c := Color(0.12, 0.11, 0.16).lerp(Color(0.15, 0.75, 0.3) if good else Color(0.85, 0.18, 0.22), tint)
	demo.draw_rect(r, c)
	demo.draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)
	for k in int(r.size.x / 8) - 1:  # закарлючки
		var x := r.position.x + 4 + k * 7
		demo.draw_polyline(PackedVector2Array([Vector2(x, r.position.y + 12), Vector2(x + 2, r.position.y + 8), Vector2(x + 4, r.position.y + 13)]), Color(0.92, 0.92, 0.95), 1.0)

func _round_btn(c: Vector2, col: Color, icon: Texture2D, hot: bool) -> void:
	demo.draw_circle(c, 22 if hot else 19, col.lightened(0.25) if hot else col)
	demo.draw_arc(c, 19, 0, TAU, 32, Color.WHITE, 1.5)
	demo.draw_texture(icon, c - Vector2(16, 18))

func _demo_stream() -> void:
	var font := demo.get_theme_default_font()
	var like := Vector2(48, 58)
	var ban := Vector2(120, 58)
	var cyc := fmod(t, 4.4)
	var phase := 0 if cyc < 2.2 else 1   # спершу зелений → ЛАЙК, потім червоний → БАН
	var local := fmod(cyc, 2.2)
	var p := clampf((local - 0.4) / 1.2, 0.0, 1.0)
	var start := Vector2(214, 14 + phase * 26)
	var target := (like if phase == 0 else ban) - Vector2(48, 9)
	var pos := start.lerp(target, p * p * (3 - 2 * p))
	_round_btn(like, Color("2fbf5a"), T_LIKE, phase == 0 and p > 0.85)
	_round_btn(ban, Color("d8343c"), T_BAN, phase == 1 and p > 0.85)
	demo.draw_string(font, like + Vector2(-14, 34), "ЛАЙК", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	demo.draw_string(font, ban + Vector2(-10, 34), "БАН", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	demo.draw_rect(Rect2(208, 4, 106, 88), Color(0.05, 0.04, 0.08, 0.8))
	demo.draw_string(font, Vector2(212, 12), "ЧАТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.5))
	if phase == 0:
		_chat_msg(Rect2(Vector2(212, 40), Vector2(98, 18)), false)
	_chat_msg(Rect2(Vector2(212, 66), Vector2(98, 18)), true, 0.5)
	if local < 2.0:
		_chat_msg(Rect2(pos, Vector2(98, 18)), phase == 0)
		_hand(pos + Vector2(40, 10), p > 0.0 and p < 1.0)
	_arrow(Vector2(200, 30), Vector2(160, 46), Color(1, 1, 1, 0.35))

func _demo_drive() -> void:
	var font := demo.get_theme_default_font()
	demo.draw_rect(Rect2(0, 0, 320, 28), Color("b8cce6"))
	demo.draw_rect(Rect2(0, 28, 320, 68), Color("e6edf6"))
	demo.draw_colored_polygon(PackedVector2Array([Vector2(150, 28), Vector2(170, 28), Vector2(290, 96), Vector2(30, 96)]), Color("55575f"))
	for k in 5:  # розділова, що біжить на нас
		var p := fmod(t * 1.6 + k * 0.2, 1.0)
		var y := 28.0 + 68.0 * p * p
		demo.draw_rect(Rect2(159 - p * 2, y, 2 + p * 4, 2 + p * 6), Color("f4f0d8"))
	var cyc := fmod(t, 3.0)
	var lane := -1.0 if cyc > 1.2 else 1.0          # машина перескакує зі смуги, де міна
	var mine_p := clampf(cyc / 1.6, 0.0, 1.0)
	var my := 28.0 + 68.0 * mine_p * mine_p
	var mx := 160.0 + 60.0 * mine_p * mine_p
	var ms := 6.0 + 22.0 * mine_p * mine_p
	if cyc < 1.8:
		demo.draw_texture_rect(load("res://assets/mine.png"), Rect2(mx - ms / 2.0, my - ms / 3.0, ms, ms / 2.0), false)
	var car_x := 160.0 + lane * 60.0
	demo.draw_texture_rect(load("res://assets/pickup_rear.png"), Rect2(car_x - 28, 58, 56, 38), false)
	_key(Vector2(24, 60), "<", lane < 0.0 and cyc < 1.5)
	_key(Vector2(296, 60), ">", false)
	demo.draw_string(font, Vector2(8, 16), "об'їжджай міни!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c0302c"))

func _demo_speed() -> void:
	var font := demo.get_theme_default_font()
	demo.draw_rect(Rect2(100, 4, 120, 88), Color(0.05, 0.04, 0.08, 0.8))
	var speed := 1.0 + fmod(t, 6.0) * 0.9      # чат прискорюється
	var tint := lerpf(0.75, 0.3, fmod(t, 6.0) / 6.0)  # і блідне
	for k in 6:
		var y := 92.0 - fmod(t * 22.0 * speed + k * 22.0, 110.0)
		_chat_msg(Rect2(Vector2(104, y), Vector2(112, 18)), k % 3 != 1, tint)
	demo.draw_rect(Rect2(100, 0, 120, 4), Color(0.13, 0.15, 0.2))
	_arrow(Vector2(250, 80), Vector2(250, 20), Color("ff8040"))
	demo.draw_string(font, Vector2(234, 92), "швидше!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ff8040"))
	demo.draw_string(font, Vector2(8, 30), "x%.1f" % speed, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("fbe14a"))
	demo.draw_string(font, Vector2(8, 52), "кольори", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("c8c0d0"))
	demo.draw_string(font, Vector2(8, 64), "блідішають", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("c8c0d0"))
