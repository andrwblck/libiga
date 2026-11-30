extends Control
## Шафа з подарунками: дерев'яні полиці на весь екран (як книжкові), гортаються вгору-вниз —
## пальцем, коліщатком миші або W/S. Торкнись речі — внизу її опис.
##
## Нова річ у шафі: додай її id у ITEMS.
##  • подарунок (колекційна річ з власною картинкою) — опис у Game.GIFTS, картинка в assets/gifts/;
##  • товар з онлайн-магазину — опис у Game.SHOP_ITEMS (іконка 24x24 з assets/shop_items.png).

signal closed

const Menu := preload("res://scripts/menu.gd")

const ITEMS := ["leb1ga_pop", "raptor", "gun_man", "knit_pillow", "woody_pop", "dog_books", "book_fish", "book_legion", "book_wof", "book_misha",
	"armor", "mavic", "boots", "tyre", "wheel"]
const PLACES := 40                 # місць на полицях (вільні — «скоро»)
const CELL := Vector2(88, 92)      # одне місце на полиці
const TOP := 30.0                  # шапка
const BOTTOM := 34.0               # рядок з описом
const SIDE := 22.0                 # бокові стійки шафи

var icons: Texture2D = load("res://assets/shop_items.png")
var gift_tex := {}  # id -> Texture2D (вантажимо при першому показі)
var font: Font = ThemeDB.fallback_font
var scroll := 0.0
var vel := 0.0
var dragging := false
var drag_moved := 0.0
var selected := -1
var back_btn := Button.new()

func _ready() -> void:
	_fit()
	mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.text = "Назад"
	Menu._style_button(back_btn)
	back_btn.add_theme_font_size_override("font_size", 11)
	back_btn.custom_minimum_size = Vector2(64, 22)
	back_btn.pressed.connect(close)
	add_child(back_btn)
	get_viewport().size_changed.connect(_fit)
	hide()

func open() -> void:
	scroll = 0.0
	vel = 0.0
	selected = -1
	show()
	_fit()
	back_btn.grab_focus()
	Game.sfx("click")

func close() -> void:
	if not visible:
		return
	hide()
	Game.sfx("click")
	closed.emit()

## На весь видимий екран (на широких телефонах він ширший за 480)
func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size
	back_btn.position = Vector2(size.x - 70, 4)

# ---------------------------------------------------------------- розкладка
func _cols() -> int:
	return maxi(1, int((size.x - SIDE * 2.0) / CELL.x))

func _x0() -> float:
	return floorf((size.x - _cols() * CELL.x) / 2.0)

func _rows() -> int:
	return ceili(float(PLACES) / _cols())

func max_scroll() -> float:
	return maxf(0.0, _rows() * CELL.y + 8.0 - (size.y - TOP - BOTTOM))

func _cell_rect(i: int) -> Rect2:
	var c := i % _cols()
	var r := i / _cols()
	return Rect2(_x0() + c * CELL.x, TOP + 4.0 + r * CELL.y - scroll, CELL.x, CELL.y)

func item_at(pos: Vector2) -> int:
	if pos.y < TOP or pos.y > size.y - BOTTOM:
		return -1
	for i in mini(PLACES, ITEMS.size()):
		if _cell_rect(i).has_point(pos):
			return i
	return -1

# ---------------------------------------------------------------- гортання
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				vel = 0.0
				scroll -= 28.0
			MOUSE_BUTTON_WHEEL_DOWN:
				vel = 0.0
				scroll += 28.0
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					dragging = true
					drag_moved = 0.0
					vel = 0.0
				else:
					dragging = false
					if drag_moved < 6.0:  # це був дотик, а не гортання
						var i := item_at(event.position)
						if i != -1 and i != selected:
							selected = i
							Game.sfx("click")
						elif selected != -1:
							selected = -1  # торкнувся повз або ту саму річ — картку закрито
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		scroll -= event.relative.y
		drag_moved += absf(event.relative.y)
		vel = -event.relative.y * 50.0
		accept_event()

func _process(delta: float) -> void:
	if not visible:
		return
	if Input.is_action_pressed("move_up"):
		scroll -= 220.0 * delta
	elif Input.is_action_pressed("move_down"):
		scroll += 220.0 * delta
	if not dragging:
		scroll += vel * delta
		vel = move_toward(vel, 0.0, 900.0 * delta)  # інерція після змаху пальцем
	scroll = clampf(scroll, 0.0, max_scroll())
	queue_redraw()

# ---------------------------------------------------------------- малювання
func _text(pos: Vector2, s: String, sz: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(font, pos, s, align, w, sz, 3, Color("18141c"))
	draw_string(font, pos, s, align, w, sz, col)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var x0 := _x0()
	var inner := _cols() * CELL.x
	# задня стінка шафи — вертикальні дошки
	draw_rect(Rect2(0, 0, w, h), Color("2e1d12"))
	var bx := x0 - 8.0
	while bx < x0 + inner + 8.0:
		draw_rect(Rect2(bx, 0, 1, h), Color("24160d"))
		draw_rect(Rect2(bx + 1, 0, 1, h), Color("3a2617"))
		bx += 22.0
	# полиці з речами
	for r in _rows():
		var ty := TOP + 4.0 + r * CELL.y - scroll
		if ty > h or ty + CELL.y < TOP - 10.0:
			continue
		var py := ty + CELL.y - 26.0  # верх дошки
		draw_rect(Rect2(x0 - 8, py + 10, inner + 16, 6), Color(0, 0, 0, 0.35))      # тінь під полицею
		draw_rect(Rect2(x0 - 8, py, inner + 16, 10), Color("8a5a32"))
		draw_rect(Rect2(x0 - 8, py, inner + 16, 2), Color("b8834c"))
		draw_rect(Rect2(x0 - 8, py + 9, inner + 16, 1), Color("4a2e18"))
		for c in _cols():
			var i := r * _cols() + c
			if i >= PLACES:
				break
			var cx := x0 + c * CELL.x + CELL.x / 2.0
			if i < ITEMS.size():
				_draw_item(i, cx, py)
			else:  # вільне місце під майбутні подарунки
				draw_rect(Rect2(cx - 18, py - 36, 36, 34), Color(1, 1, 1, 0.05))
				draw_rect(Rect2(cx - 18, py - 36, 36, 34), Color(1, 1, 1, 0.12), false, 1.0)
				_text(Vector2(cx - 18, py - 14), "?", 14, Color(1, 1, 1, 0.25), 36, HORIZONTAL_ALIGNMENT_CENTER)
				_text(Vector2(cx - CELL.x / 2.0, py + 22), "скоро", 8, Color(1, 1, 1, 0.3), CELL.x, HORIZONTAL_ALIGNMENT_CENTER)
	# бокові стійки шафи
	for sx in [x0 - 18.0, x0 + inner + 8.0]:
		draw_rect(Rect2(sx, 0, 10, h), Color("5c3a20"))
		draw_rect(Rect2(sx + 1, 0, 2, h), Color("8a5a32"))
		draw_rect(Rect2(sx + 8, 0, 2, h), Color("3a2414"))
	# смужка прокрутки
	var ms := max_scroll()
	if ms > 0.0:
		var track := h - TOP - BOTTOM - 8.0
		var bar := maxf(18.0, track * (h - TOP - BOTTOM) / (h - TOP - BOTTOM + ms))
		var by := TOP + 4.0 + (track - bar) * scroll / ms
		draw_rect(Rect2(w - 5, TOP + 4, 3, track), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(w - 5, by, 3, bar), Color("fbe14a"))
	if selected >= 0:
		_draw_card(ITEMS[selected], w, h)
	# шапка
	draw_rect(Rect2(0, 0, w, TOP), Color("1b1320"))
	draw_rect(Rect2(0, TOP - 2, w, 2), Color("5c3a20"))
	_text(Vector2(10, 20), "Шафа з подарунками", 14, Color("fbe14a"))
	# рядок опису
	draw_rect(Rect2(0, h - BOTTOM, w, BOTTOM), Color("1b1320"))
	draw_rect(Rect2(0, h - BOTTOM, w, 2), Color("5c3a20"))
	if selected >= 0:
		var it := _def(ITEMS[selected])
		_text(Vector2(10, h - BOTTOM + 14), it["name"], 11, Color.WHITE)
		_text(Vector2(10, h - BOTTOM + 28), _info(ITEMS[selected]), 9, Color("c8c0d0"))
	else:
		_text(Vector2(10, h - BOTTOM + 21), "Гортай полиці вгору-вниз · торкнись речі, щоб роздивитись", 10, Color("c8c0d0"))

func _def(id: String) -> Dictionary:
	return Game.GIFTS[id] if Game.GIFTS.has(id) else Game.SHOP_ITEMS[id]

func _have(id: String) -> int:
	return int(Game.gifts.get(id, 0)) if Game.GIFTS.has(id) else Game.home_items.count(id)

func _tex(id: String) -> Texture2D:
	if not gift_tex.has(id):
		gift_tex[id] = load(Game.GIFTS[id]["tex"])
	return gift_tex[id]

func _info(id: String) -> String:
	if Game.GIFTS.has(id):
		return "%s · у шафі: %d" % [Game.GIFTS[id]["desc"], _have(id)]
	var it: Dictionary = Game.SHOP_ITEMS[id]
	return "Вдома: %d · у пікапі: %d · ціна ~%s" % [Game.home_items.count(id), Game.car_slots.count(id), Game.money(it["price"])]

func _draw_item(i: int, cx: float, py: float) -> void:
	var id: String = ITEMS[i]
	var it := _def(id)
	var have := _have(id)
	if i == selected:
		draw_rect(Rect2(cx - CELL.x / 2.0 + 4, py - 54, CELL.x - 8, 82), Color(0.98, 0.88, 0.29, 0.15))
		draw_rect(Rect2(cx - CELL.x / 2.0 + 4, py - 54, CELL.x - 8, 82), Color("fbe14a"), false, 1.0)
	draw_rect(Rect2(cx - 20, py - 3, 40, 3), Color(0, 0, 0, 0.3))  # тінь речі на полиці
	var tint := Color.WHITE if have > 0 else Color(1, 1, 1, 0.75)
	if Game.GIFTS.has(id):  # подарунок стоїть на полиці у справжній величині
		var t := _tex(id)
		draw_texture(t, Vector2(cx - t.get_width() / 2.0, py - t.get_height()).round(), tint)
	else:
		draw_texture_rect_region(icons, Rect2(cx - 24, py - 46, 48, 48), Rect2(int(it["icon"]) * 24, 0, 24, 24), tint)
	if have > 0:
		_text(Vector2(cx + (21.0 if Game.GIFTS.has(id) else 14.0), py - 40), "×%d" % have, 10, Color("fbe14a"))
	_text(Vector2(cx - CELL.x / 2.0, py + 22), it["short"], 9, Color("f0ece0") if have > 0 else Color(1, 1, 1, 0.55), CELL.x, HORIZONTAL_ALIGNMENT_CENTER)

## Картка праворуч: вибрана річ крупно, щоб роздивитись деталі
func _draw_card(id: String, w: float, h: float) -> void:
	var cw := 132.0
	var r := Rect2(w - cw - 12, TOP + 6, cw, h - TOP - BOTTOM - 12)
	draw_rect(r, Color(0.07, 0.05, 0.09, 0.94))
	draw_rect(r, Color("fbe14a"), false, 1.0)
	var c := r.get_center()
	if Game.GIFTS.has(id):
		var t := _tex(id)
		var k := floorf(minf((r.size.x - 16) / t.get_width(), (r.size.y - 28) / t.get_height()))
		var sz := Vector2(t.get_width(), t.get_height()) * maxf(k, 1.0)
		draw_texture_rect(t, Rect2((c - sz / 2.0 - Vector2(0, 8)).round(), sz), false)
	else:
		draw_texture_rect_region(icons, Rect2((c - Vector2(48, 56)).round(), Vector2(96, 96)), Rect2(int(Game.SHOP_ITEMS[id]["icon"]) * 24, 0, 24, 24))
	_text(Vector2(r.position.x, r.end.y - 8), _def(id)["short"], 11, Color("fbe14a"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
