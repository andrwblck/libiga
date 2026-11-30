extends CanvasLayer
## Інтерфейс: серця HP, золото, улов, спливаючі повідомлення, вікно діалогу.

var heart_tex: Texture2D = load("res://assets/heart.png")
var hearts := HBoxContainer.new()
var gold_label := Label.new()
var fish_label := Label.new()
var toast_label := Label.new()
var toast_panel := PanelContainer.new()  # підказка з фоном (щоб не зливалась з HUD і світом)
var toast_tween: Tween
var toast_top := false  # підказка зараз угорі (бо відкрите меню)
var clock_label := Label.new()
var seed_label := Label.new()
var water_label := Label.new()
var seed_icon := TextureRect.new()
var shop := PanelContainer.new()
var shop_list := VBoxContainer.new()
var shop_info := Label.new()
var fade := ColorRect.new()
const SEEDS_TEX := preload("res://assets/seeds.png")
const PRODUCE_TEX := preload("res://assets/produce.png")
var house_panel := PanelContainer.new()
var wardrobe: Control = preload("res://scripts/wardrobe.gd").new()  # шафа з подарунками
var bank_label := Label.new()
var online_panel := PanelContainer.new()
var car_panel := PanelContainer.new()
var load_panel := PanelContainer.new()
const SHOP_TEX := preload("res://assets/shop_items.png")
var pause_panel := PanelContainer.new()
var pause_sound: Button
var pause_music: Button
const Menu := preload("res://scripts/menu.gd")
var dialogue_panel := PanelContainer.new()
var dialogue_label := Label.new()
var lines: PackedStringArray = []
var line_index := 0
var speaker := ""

func _ready() -> void:
	add_to_group("ui")
	layer = 2  # над снігопадом
	hearts.position = Vector2(4, 4)
	hearts.add_theme_constant_override("separation", 0)
	add_child(hearts)

	gold_label.position = Vector2(4, 16)
	gold_label.text = "Золото: 0"
	_style_label(gold_label, Color("fbe14a"), 11)
	add_child(gold_label)
	fish_label.position = Vector2(4, 31)
	fish_label.text = "Улов: 0"
	_style_label(fish_label, Color("a8dcf0"), 11)
	add_child(fish_label)

	clock_label.position = Vector2(300, 4)
	clock_label.size = Vector2(110, 16)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(clock_label, Color("f0ece0"), 11)
	add_child(clock_label)
	seed_icon.position = Vector2(4, 47)
	add_child(seed_icon)
	seed_label.position = Vector2(22, 46)
	_style_label(seed_label, Color("e8f0c0"), 10)
	add_child(seed_label)
	water_label.position = Vector2(4, 61)
	_style_label(water_label, Color("8fd0ff"), 10)
	add_child(water_label)
	bank_label.position = Vector2(4, 75)
	_style_label(bank_label, Color("ffb0d8"), 10)
	add_child(bank_label)
	for pnl in [online_panel, car_panel, load_panel]:
		pnl.add_theme_stylebox_override("panel", Menu.panel_style())
		pnl.hide()
		add_child(pnl)
	_build_shop()
	_build_house_menu()
	fade.color = Color(0.03, 0.02, 0.08, 0.0)
	fade.size = Vector2(480, 270)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)

	var tstyle := StyleBoxFlat.new()
	tstyle.bg_color = Color(0.06, 0.05, 0.09, 0.82)
	tstyle.border_color = Color(1, 1, 1, 0.3)
	tstyle.set_border_width_all(1)
	tstyle.content_margin_left = 8
	tstyle.content_margin_right = 8
	tstyle.content_margin_top = 3
	tstyle.content_margin_bottom = 4
	toast_panel.add_theme_stylebox_override("panel", tstyle)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(toast_label, Color.WHITE, 11)
	toast_panel.add_child(toast_label)
	toast_panel.modulate.a = 0.0
	add_child(toast_panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.12, 0.2, 0.92)
	style.border_color = Color("cbdbfc")
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	dialogue_panel.add_theme_stylebox_override("panel", style)
	dialogue_panel.position = Vector2(105, 190)
	dialogue_panel.size = Vector2(270, 72)
	dialogue_label.add_theme_font_size_override("font_size", 11)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size = Vector2(262, 64)
	dialogue_panel.add_child(dialogue_label)
	dialogue_panel.hide()
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.gui_input.connect(_on_dialogue_click)  # на телефоні — торкнись вікна, щоб гортати
	add_child(dialogue_panel)

	wardrobe.closed.connect(house_menu)  # «Назад» із шафи — знову меню хати
	add_child(wardrobe)
	add_child(preload("res://scripts/touch_controls.gd").new())

	# пауза (працює, коли гра на паузі)
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_theme_stylebox_override("panel", Menu.panel_style())
	pause_panel.position = Vector2(160, 70)
	pause_panel.custom_minimum_size = Vector2(160, 0)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	var pt := Label.new()
	pt.text = "ПАУЗА"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu._style(pt, 16, Color("fbe14a"), 4)
	pv.add_child(pt)
	_pause_button(pv, "Продовжити", toggle_pause)
	pause_music = _pause_button(pv, "", _on_pause_music)
	pause_sound = _pause_button(pv, "", _on_pause_sound)
	_pause_button(pv, "Головне меню", Game.go_to_menu)
	pause_panel.add_child(pv)
	pause_panel.hide()
	add_child(pause_panel)
	_update_pause_sound()

	Game.hp_changed.connect(_on_hp_changed)
	Game.gold_changed.connect(_on_gold_changed)
	Game.fish_changed.connect(_on_fish_changed)
	Game.inventory_changed.connect(_on_inventory_changed)
	_on_inventory_changed()
	get_viewport().size_changed.connect(_layout)
	_layout()
	Game.toast.connect(_on_toast)
	Game.dialogue_started.connect(_on_dialogue_started)

## Розкладка під реальний розмір екрана (на широких телефонах він ширший за 480)
func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	clock_label.position = Vector2(s.x - 196, 4)
	fade.size = s
	_place_toast()
	dialogue_panel.position = Vector2((s.x - 270) / 2.0, s.y - 80)
	pause_panel.position = Vector2((s.x - 160) / 2.0, s.y / 2.0 - 80)
	shop.position = Vector2((s.x - 340) / 2.0, 22)

# ---------------------------------------------------------------- город: HUD
func _process(_delta: float) -> void:
	clock_label.text = Game.clock_text()
	if toast_panel.modulate.a > 0.0 and _toast_on_top() != toast_top:
		_place_toast()  # відкрилось/закрилось меню — підказка переїжджає

func _on_inventory_changed() -> void:
	bank_label.text = "Банка: %s" % Game.money(Game.bank)
	if online_panel.visible:
		_fill_online()
	if load_panel.visible:
		_fill_load()
	var id := Game.selected_seed
	var n: int = Game.seeds.get(id, 0)
	var at := AtlasTexture.new()
	at.atlas = SEEDS_TEX
	at.region = Rect2(Game.CROPS[id]["idx"] * 16, 0, 16, 16)
	seed_icon.texture = at
	seed_icon.modulate.a = 1.0 if n > 0 else 0.4
	seed_label.text = "%s ×%d  (Q — інше)" % [Game.CROPS[id]["short"], n]
	water_label.text = "Лійка: %d/%d" % [Game.water, Game.CAN_MAX]
	if shop.visible:
		_fill_shop()

# ---------------------------------------------------------------- магазин Баби Галі
func _build_shop() -> void:
	shop.add_theme_stylebox_override("panel", Menu.panel_style())
	shop.position = Vector2(70, 22)
	shop.custom_minimum_size = Vector2(340, 0)
	shop.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var title := Label.new()
	title.text = "Баба Галя: насіння і скупка врожаю"
	Menu._style(title, 12, Color("fbe14a"), 3)
	v.add_child(title)
	_style_label(shop_info, Color("f0ece0"), 10)
	v.add_child(shop_info)
	v.add_child(shop_list)
	shop.add_child(v)
	shop.hide()
	add_child(shop)

func open_shop() -> void:
	Game.in_dialogue = true
	_fill_shop()
	shop.show()
	Game.sfx("talk")

func close_shop() -> void:
	shop.hide()
	Game.sfx("click")
	Game.call_deferred("end_dialogue")

func _fill_shop() -> void:
	for c in shop_list.get_children():
		c.queue_free()
	shop_info.text = "Золото: %d   ·   урожаю на %d золота" % [Game.gold, Game.produce_value()]
	for id in Game.CROP_ORDER:
		var crop: Dictionary = Game.CROPS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var ic := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = SEEDS_TEX
		at.region = Rect2(crop["idx"] * 16, 0, 16, 16)
		ic.texture = at
		row.add_child(ic)
		var lbl := Label.new()
		lbl.text = "%s · %d дн. · є %d" % [crop["name"], crop["days"], Game.seeds.get(id, 0)]
		lbl.custom_minimum_size = Vector2(222, 0)
		_style_label(lbl, Color.WHITE, 9)
		row.add_child(lbl)
		var buy := Button.new()
		buy.text = "Купити %d" % crop["seed"]
		buy.custom_minimum_size = Vector2(76, 18)
		Menu._style_button(buy)
		buy.add_theme_font_size_override("font_size", 9)
		buy.disabled = Game.gold < crop["seed"]
		buy.pressed.connect(_on_buy.bind(id))
		row.add_child(buy)
		shop_list.add_child(row)
	var bottom := HBoxContainer.new()
	var sell := Button.new()
	sell.text = "Продати урожай (+%d)" % Game.produce_value()
	sell.disabled = Game.produce_value() == 0
	sell.custom_minimum_size = Vector2(180, 22)
	Menu._style_button(sell)
	sell.add_theme_font_size_override("font_size", 10)
	sell.pressed.connect(shop_sell)
	bottom.add_child(sell)
	var close := Button.new()
	close.text = "Закрити"
	close.custom_minimum_size = Vector2(90, 22)
	Menu._style_button(close)
	close.add_theme_font_size_override("font_size", 10)
	close.pressed.connect(close_shop)
	bottom.add_child(close)
	shop_list.add_child(bottom)
	close.call_deferred("grab_focus")

func _on_buy(id: String) -> void:
	if Game.buy_seed(id):
		Game.sfx("coin")
		Game.show_toast("Купив насіння: %s" % Game.CROPS[id]["name"])
	_fill_shop()

func shop_sell() -> void:
	var earned := Game.sell_produce()
	if earned > 0:
		Game.sfx("coin")
		Game.show_toast("Баба Галя купила урожай за %d золота. «Ой, які гарні!»" % earned)
	_fill_shop()

# ---------------------------------------------------------------- хата: стрім або сон
func _build_house_menu() -> void:
	house_panel.add_theme_stylebox_override("panel", Menu.panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	var t := Label.new()
	t.text = "Вдома"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu._style(t, 14, Color("fbe14a"), 4)
	v.add_child(t)
	_pause_button(v, "Стрімити (на банку)", _on_house_stream)
	_pause_button(v, "Онлайн-магазин", _on_house_online)
	_pause_button(v, "Шафа з подарунками", _on_house_wardrobe)
	_pause_button(v, "Спати", _on_house_sleep)
	_pause_button(v, "Назад", close_house_menu)
	house_panel.add_child(v)
	house_panel.hide()
	add_child(house_panel)

func house_menu() -> void:
	var s := get_viewport().get_visible_rect().size
	house_panel.position = Vector2((s.x - 160) / 2.0, s.y / 2.0 - 84)
	house_panel.show()
	Game.in_dialogue = true
	Game.sfx("click")
	house_panel.get_child(0).get_child(1).grab_focus()

func close_house_menu() -> void:
	house_panel.hide()
	Game.call_deferred("end_dialogue")

func _on_house_wardrobe() -> void:
	house_panel.hide()
	Game.in_dialogue = true
	wardrobe.open()

# ---------------------------------------------------------------- онлайн-магазин
func _on_house_online() -> void:
	house_panel.hide()
	Game.sfx("click")
	_open_panel(online_panel)
	_fill_online()

func _open_panel(pnl: PanelContainer) -> void:
	for p in [online_panel, car_panel, load_panel, house_panel]:
		p.hide()
	Game.in_dialogue = true
	pnl.show()

func close_panels() -> void:
	for p in [online_panel, car_panel, load_panel]:
		p.hide()
	Game.sfx("click")
	Game.call_deferred("end_dialogue")

func _center(pnl: PanelContainer) -> void:
	var s := get_viewport().get_visible_rect().size
	pnl.reset_size()
	pnl.position = ((s - pnl.get_combined_minimum_size()) / 2.0).round()

func _icon(idx: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = SHOP_TEX
	at.region = Rect2(idx * 24, 0, 24, 24)
	return at

func _small_btn(text: String, w: float, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 20)
	Menu._style_button(b)
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(cb)
	return b

func _fill_online() -> void:
	for c in online_panel.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var t := Label.new()
	t.text = "Онлайн-магазин"
	Menu._style(t, 13, Color("fbe14a"), 4)
	v.add_child(t)
	var info := Label.new()
	var going := Game.orders.size() - Game.arrived_count()
	info.text = "На банці: %s   ·   у дорозі: %d" % [Game.money(Game.bank), going]
	_style_label(info, Color("ffb0d8"), 10)
	v.add_child(info)
	for id in Game.SHOP_ORDER:
		var it: Dictionary = Game.SHOP_ITEMS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		var ic := TextureRect.new()
		ic.texture = _icon(it["icon"])
		row.add_child(ic)
		var l := Label.new()
		l.text = "%s\n~%s" % [it["name"], Game.money(it["price"])]
		l.custom_minimum_size = Vector2(196, 0)
		_style_label(l, Color.WHITE, 9)
		row.add_child(l)
		var b := _small_btn("Замовити", 80, _on_order.bind(id))
		b.disabled = Game.bank < it["price"]
		row.add_child(b)
		v.add_child(row)
	var note := Label.new()
	note.text = "Доставка ~3 год. Посилка — біля сходів хати."
	_style_label(note, Color("c8c0d0"), 9)
	v.add_child(note)
	v.add_child(_small_btn("Закрити", 90, close_panels))
	online_panel.add_child(v)
	_center(online_panel)

func _on_order(id: String) -> void:
	if Game.buy_online(id):
		Game.sfx("coin")
		Game.show_toast("Замовлено: %s. Доставка через ~3 години" % Game.SHOP_ITEMS[id]["short"])
	_fill_online()

# ---------------------------------------------------------------- пікап: меню і завантаження
func car_menu() -> void:
	for c in car_panel.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	var t := Label.new()
	t.text = "Пікап"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu._style(t, 14, Color("fbe14a"), 4)
	v.add_child(t)
	_pause_button(v, "Завантажити", _on_car_load)
	var go := _pause_button(v, "В дорогу (%d)" % Game.cargo_count(), _on_car_go)
	go.disabled = Game.cargo_count() == 0
	_pause_button(v, "Назад", close_panels)
	car_panel.add_child(v)
	_open_panel(car_panel)
	_center(car_panel)
	Game.sfx("click")
	v.get_child(1).grab_focus()

func _on_car_go() -> void:
	car_panel.hide()
	Game.sfx("click")
	if not Game.start_drive():
		Game.show_toast("Кузов порожній — спершу завантаж речі")
		Game.call_deferred("end_dialogue")

func _on_car_load() -> void:
	Game.sfx("click")
	_open_panel(load_panel)
	_fill_load()

func _fill_load() -> void:
	for c in load_panel.get_children():
		c.queue_free()
	var used := Game.CAR_SLOTS - Game.car_slots.count("")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var t := Label.new()
	t.text = "Завантаження пікапа · %d / %d" % [used, Game.CAR_SLOTS]
	Menu._style(t, 12, Color("fbe14a"), 4)
	v.add_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	# зліва — посилки вдома
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(130, 0)
	var lt := Label.new()
	lt.text = "Вдома (торкнись — у машину):"
	lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lt.custom_minimum_size = Vector2(130, 0)
	_style_label(lt, Color("c8c0d0"), 9)
	left.add_child(lt)
	if Game.home_items.is_empty():
		var e := Label.new()
		e.text = "Нема речей.\nЗамов в онлайн-магазині\nі забери посилку."
		_style_label(e, Color(1, 1, 1, 0.6), 9)
		left.add_child(e)
	for i in mini(Game.home_items.size(), 5):
		var id: String = Game.home_items[i]
		var b := _small_btn(Game.SHOP_ITEMS[id]["short"], 126, _on_load_item.bind(i))
		b.icon = _icon(Game.SHOP_ITEMS[id]["icon"])
		b.custom_minimum_size = Vector2(126, 24)
		left.add_child(b)
	if Game.home_items.size() > 5:
		var more := Label.new()
		more.text = "…і ще %d" % (Game.home_items.size() - 5)
		_style_label(more, Color(1, 1, 1, 0.6), 9)
		left.add_child(more)
	h.add_child(left)
	# справа — 20 слотів (торкнись заповнений — вийняти)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for s in Game.CAR_SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 30)
		Menu._style_button(b)
		var id: String = Game.car_slots[s]
		if id != "":
			b.icon = _icon(Game.SHOP_ITEMS[id]["icon"])
			b.tooltip_text = Game.SHOP_ITEMS[id]["name"]
			var full := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			full.bg_color = Color(0.42, 0.39, 0.5, 0.95)  # заповнений слот світліший — темні речі (шини) видно
			b.add_theme_stylebox_override("normal", full)
		b.pressed.connect(_on_slot.bind(s))
		grid.add_child(b)
	h.add_child(grid)
	v.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var all := _small_btn("Завантажити все", 130, _on_load_all)
	all.disabled = Game.home_items.is_empty() or used >= Game.CAR_SLOTS
	row.add_child(all)
	row.add_child(_small_btn("Закрити", 90, close_panels))
	v.add_child(row)
	load_panel.add_child(v)
	_center(load_panel)

func _on_load_item(i: int) -> void:
	if Game.load_into_car(i):
		Game.sfx("putdown")
	else:
		Game.show_toast("У пікапі нема місця (20 слотів)")
	_fill_load()

func _on_load_all() -> void:
	var n := 0
	while not Game.home_items.is_empty() and Game.load_into_car(0):
		n += 1
	if n > 0:
		Game.sfx("putdown")
		Game.show_toast("Завантажено в пікап: %d" % n)
	_fill_load()

func _on_slot(s: int) -> void:
	if Game.car_slots[s] != "":
		Game.unload_slot(s)
		Game.sfx("click")
	_fill_load()

func _on_house_stream() -> void:
	house_panel.hide()
	Game.sfx("click")
	Game.start_stream()

func _on_house_sleep() -> void:
	house_panel.hide()
	Game.in_dialogue = false
	sleep()

# ---------------------------------------------------------------- сон
func sleep() -> void:
	if Game.hour < 18.0 and Game.day > 0:
		Game.show_toast("Ще рано спати (спати можна з 18:00). Зараз %s" % Game.clock_text().split("· ")[1])
		return
	Game.in_dialogue = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.7)
	tw.tween_callback(func(): Game.new_day())
	tw.tween_callback(func(): Game.sfx("sleep"))
	tw.tween_interval(0.9)
	tw.tween_property(fade, "color:a", 0.0, 0.7)
	tw.tween_callback(func(): Game.show_toast("Ранок! День %d. Полите підросло" % Game.day))
	tw.tween_callback(Game.end_dialogue)

func _pause_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 24)
	Menu._style_button(b)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	pause_panel.visible = p
	Game.sfx("click")
	if p:
		if toast_tween:
			toast_tween.kill()
		toast_panel.modulate.a = 0.0  # стара підказка не висить під меню паузи
		pause_panel.get_child(0).get_child(1).grab_focus()

func _on_pause_sound() -> void:
	Game.set_sound(not Game.sound_on)
	Game.sfx("click")
	_update_pause_sound()

func _on_pause_music() -> void:
	Game.set_music(not Game.music_on)
	Game.sfx("click")
	_update_pause_sound()

func _update_pause_sound() -> void:
	pause_music.text = "Музика: увімк" if Game.music_on else "Музика: вимк"
	pause_sound.text = "Звук: увімк" if Game.sound_on else "Звук: вимк"

func _style_label(l: Label, col: Color, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("18141c"))
	l.add_theme_constant_override("outline_size", 3)

func _on_fish_changed(count: int, value: int) -> void:
	fish_label.text = "Улов: %d (на %d золота)" % [count, value] if count > 0 else "Улов: 0"

func _on_toast(text: String) -> void:
	toast_label.text = text
	_place_toast()
	if toast_tween:
		toast_tween.kill()
	toast_panel.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(2.4)
	toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.5)

## Підказка — знизу по центру (між джойстиком і кнопками, над вікном діалогу);
## коли відкрите меню чи міні-гра — зверху, щоб нічого не перекривати.
func _place_toast() -> void:
	var s := get_viewport().get_visible_rect().size
	var w := minf(260.0, s.x - 220.0)
	toast_label.custom_minimum_size = Vector2(w, 0)
	toast_panel.reset_size()
	var sz := toast_panel.get_combined_minimum_size()
	toast_top = _toast_on_top()
	var y := 4.0 if toast_top else s.y - 92.0 - sz.y
	toast_panel.position = Vector2(((s.x - sz.x) / 2.0), y).round()

func _toast_on_top() -> bool:
	return modal_open() or get_tree().get_first_node_in_group("minigame") != null

## Чи відкрите вікно, що перекриває гру (тоді сенсорні кнопки ховаються)
func modal_open() -> bool:
	return shop.visible or house_panel.visible or wardrobe.visible or online_panel.visible or car_panel.visible \
		or load_panel.visible or pause_panel.visible or Game.tutorial.is_open()

func _on_dialogue_click(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_advance_dialogue()

func _on_gold_changed(v: int) -> void:
	gold_label.text = "Золото: %d" % v

func _on_hp_changed(hp: int, max_hp: int) -> void:
	for c in hearts.get_children():
		c.queue_free()
	for i in max_hp:
		var at := AtlasTexture.new()
		at.atlas = heart_tex
		at.region = Rect2(0 if i < hp else 12, 0, 12, 11)
		var r := TextureRect.new()
		r.texture = at
		hearts.add_child(r)

func _on_dialogue_started(who: String, new_lines: PackedStringArray) -> void:
	speaker = who
	lines = new_lines
	line_index = 0
	_show_line()
	dialogue_panel.show()

func _show_line() -> void:
	Game.sfx("talk")
	dialogue_label.text = "%s: %s\n[E або торкнись — далі]" % [speaker, lines[line_index]]

func _unhandled_input(event: InputEvent) -> void:
	if Game.tutorial.is_open():
		return
	if (online_panel.visible or car_panel.visible or load_panel.visible) and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_panels()
		return
	if wardrobe.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		wardrobe.close()
		return
	if house_panel.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_house_menu()
		return
	if shop.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close_shop()
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		toggle_pause()
		return
	if get_tree().paused or not dialogue_panel.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		get_viewport().set_input_as_handled()
		_advance_dialogue()

func _advance_dialogue() -> void:
	if not dialogue_panel.visible:
		return
	line_index += 1
	if line_index >= lines.size():
		dialogue_panel.hide()
		# відкладено, щоб те саме натискання не відкрило діалог знову
		Game.call_deferred("end_dialogue")
	else:
		_show_line()
