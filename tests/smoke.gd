extends Node
## Автотест: запускає гру і проганяє основні дії. Запуск:
##   godot --headless res://tests/smoke.tscn
## В кінці друкує "SMOKE OK" (або помилки).

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Game.tutorials_enabled = false  # інструкції перевіряємо окремо, щоб не ставили гру на паузу
	# 0. інструкції: кожна відкривається, гортається, анімація малюється, гра на паузі
	for id in Game.tutorial.PAGES:
		Game.tutorial.open(id)
		assert(get_tree().paused and Game.tutorial.is_open(), "інструкція не відкрилась: " + id)
		for k in Game.tutorial.pages.size():
			await get_tree().process_frame
			await get_tree().process_frame
			Game.tutorial._on_next()
		assert(not Game.tutorial.is_open() and not get_tree().paused, "інструкція не закрилась: " + id)
	print("інструкції: ok")
	# 0. головне меню
	var menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await frames(3)
	assert(menu.main_box.get_child_count() >= 3, "немає кнопок меню")
	var was: bool = Game.sound_on
	menu._on_sound()
	assert(Game.sound_on != was, "кнопка звуку не працює")
	menu._on_sound()
	# музика вимикається окремо від усього звуку; шина Master не глушиться ніколи
	menu._on_music()
	assert(not Game.music_on and Game.sound_on and not AudioServer.is_bus_mute(0), "кнопка музики зачепила звук")
	menu._on_music()
	menu._on_sound()
	assert(not Game.sound_on and not AudioServer.is_bus_mute(0), "вимкнення звуку не має глушити шину")
	menu._on_sound()
	assert(Game.sound_on and Game.music_on, "звук не вмикається назад")
	var track: AudioStreamWAV = Game.music.stream
	assert(track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_end > 0, "музика не зациклена")
	# довідка «Як грати» влазить в екран разом з кнопкою «Назад» (раніше «Назад» був нижче краю)
	menu._show_help(true)
	await frames(2)
	var hr: Rect2 = menu.help_panel.get_global_rect()
	var help_vs: Vector2 = menu.get_viewport_rect().size
	assert(hr.position.y >= 0.0 and hr.end.y <= help_vs.y and hr.position.x >= 0.0 and hr.end.x <= help_vs.x, "довідка не влазить в екран: %s" % hr)
	menu._show_help(false)
	assert(not menu.help_panel.visible and menu.main_box.visible, "довідка не закривається")
	print("меню: ok, кнопок ", menu.main_box.get_child_count())
	menu.queue_free()
	await frames(2)

	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(5)
	var p = get_tree().get_first_node_in_group("player")
	assert(p != null, "немає гравця")
	print("місто: ", main.city["w"], "x", main.city["h"], " тайлів, будівель поруч: ", main.loaded_buildings(), ", шматків: ", main.loaded.size())
	assert(main.loaded_buildings() > 0, "навколо старту немає будівель")
	assert(p.global_position.distance_to(main.PLAYER_START) < 2.0, "герой не на старті")

	# 1. кидок банкою: замах, політ, скалки
	p.aim = Vector2(1, 0)
	p._start_throw()
	assert(p.sprite.frame == p.FRAME_WINDUP or p.pose_frame == p.FRAME_WINDUP, "немає замаху")
	await frames(60)
	print("кидок: ok")

	# 2. риболовля в ополонці
	var pond = get_tree().get_first_node_in_group("water")
	assert(pond != null and get_tree().get_nodes_in_group("water").size() >= 5, "немає ополонок")
	# стоїмо праворуч від ополонки — герой має закинути вліво
	p.global_position = pond.global_position + Vector2(48, 0)
	p._interact()
	assert(p.fishing == p.Fishing.CASTING, "не почався закид")
	assert(p.rod.visible, "немає вудки")
	await frames(70)
	assert(p.fishing == p.Fishing.WAITING, "поплавок не долетів")
	var pd: float = pond.water_distance(p.bobber.position)
	print("поплавок в ополонці: d = ", pd)
	assert(pd < 1.5, "поплавок не в ополонці")
	assert(p.bobber.position.x < p.global_position.x, "поплавок не з того боку")
	p.fish_timer = 0.01
	await frames(3)
	assert(p.fishing == p.Fishing.BITE, "немає клювання")
	var before: int = Game.fish_count
	p._reel_in()  # підсічка
	assert(p.fishing == p.Fishing.FIGHT and p.minigame != null, "не почалось виважування")
	print("на гачку: ", p.hooked["name"], ", складність ", p.hooked["difficulty"])
	var mg = p.minigame
	var vw: float = mg.get_viewport_rect().size.x
	assert(absf(mg.position.x + mg.size.x / 2.0 - vw / 2.0) < 2.0, "міні-гра не по центру")
	var steps := 0
	while is_instance_valid(mg) and not mg.done and steps < 1200:
		mg.zone_y = clampf(mg.fish_y + mg.FISH_H / 2.0 - mg.zone_h / 2.0, 0.0, mg.TRACK_H - mg.zone_h)
		mg.zone_v = 0.0
		await get_tree().process_frame
		steps += 1
	print("виважував кадрів: ", steps)
	await frames(40)
	assert(p.fishing == p.Fishing.NONE, "виважування не завершилось")
	assert(Game.fish_count > before or p.catch_icon.visible, "риба не спіймалась")
	# програш: нічого не робимо — риба має зірватись
	p.global_position = pond.global_position + Vector2(48, 0)
	p._interact()
	await frames(70)
	p.fish_timer = 0.01
	await frames(3)
	p._reel_in()
	var mg2 = p.minigame
	mg2.progress = 0.05
	mg2.zone_y = 0.0
	mg2.fish_y = mg2.TRACK_H - mg2.FISH_H
	mg2.fish_target = mg2.fish_y
	await frames(60)
	assert(not is_instance_valid(mg2), "міні-гра не закрилась при програші")
	await frames(40)
	assert(p.fishing == p.Fishing.NONE and not p.rod.visible, "після програшу вудка не змоталась")
	print("програш: ok, улов: ", Game.fish_count, " риб на ", Game.money(Game.fish_value))

	# 3. ходьба і біг: кадри міняються, кроки звучать, бігом швидше
	p.global_position = main.PLAYER_START
	await frames(2)
	var seen := {}
	Input.action_press("move_left")
	for i in 40:
		await get_tree().physics_frame
		seen[p.sprite.frame] = true
	var walk_v: float = p.velocity.length()
	Input.action_press("sprint")
	await frames(5)
	var run_v: float = p.velocity.length()
	Input.action_release("sprint")
	Input.action_release("move_left")
	print("кадри ходьби: ", seen.keys(), ", кроків: ", p.steps_played, " (", p.last_surface, "), швидкість ", walk_v, " → бігом ", run_v)
	assert(p.steps_played >= 2, "немає звуку кроків")
	assert(seen.size() >= 4, "ноги не рухаються")
	assert(run_v > walk_v * 1.5, "біг не швидший за ходьбу")
	# поверхні: лід/дорога — «stone», поле — «snow»
	assert(main.surface_at(pond.global_position) == "stone", "лід не визначається")
	assert(main.ground_at(pond.global_position) == main.Ground.ICE, "ополонка не на льоду")
	assert(main.surface_at(Vector2(60, 60)) == "snow", "сніг у полі не визначається")

	# 4. Бурчун купує рибу — гривні на банку
	Game.fish_count = 2
	Game.fish_value = 750
	var bank0: int = Game.bank
	var npc
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			npc = n
	assert(npc != null, "немає Бурчуна")
	npc.talk()
	assert(Game.bank == bank0 + 750 and Game.fish_value == 0, "Бурчун не купив рибу")
	Game.end_dialogue()
	await frames(5)

	# 6. місто підвантажується шматками навколо героя
	var far := Vector2(main.world_size.x - 3000, main.world_size.y - 3000)
	p.global_position = far
	main._stream(true)
	var hc: Vector2i = main._chunk_of(far)
	assert(main.loaded.has(hc) and not main.loaded.has(main._chunk_of(main.PLAYER_START)), "шматки не перевантажились")
	assert(main.loaded.size() <= (main.LOAD_R * 2 + 1) * (main.LOAD_R * 2 + 1), "забагато шматків у пам'яті")
	p.global_position = main.PLAYER_START
	main._stream(true)
	print("місто: шматки ok, будівель поруч ", main.loaded_buildings())
	# герой перед стіною будь-якої будівлі малюється після неї, за будівлею — до неї
	var checked := 0
	var ok_front := 0
	var ok_back := 0
	for c in main.loaded:
		for n in main.loaded[c]:
			if is_instance_valid(n) and n.get_script() == main.BUILDING and checked < 60:
				var bx: float = n.base.x + (n.minx + n.maxx) / 2.0
				var fy: float = n.front_abs(bx)
				if main.hero_sort_key(Vector2(bx, fy + 3)) > n.sk:
					ok_front += 1
				if main.hero_sort_key(Vector2(bx, fy - 12)) < n.sk:
					ok_back += 1
				checked += 1
	# (кілька виняткових — коли перед однією будівлею одразу стоїть інша)
	assert(checked > 10 and ok_front >= checked * 0.9 and ok_back >= checked * 0.9, "герой ховається не за ту будівлю: %d/%d/%d" % [ok_front, ok_back, checked])
	await frames(3)
	assert(p.vis.is_inside_tree() and p.sprite.get_parent() == p.vis_inner, "видимий герой не окремим вузлом")
	print("сортування героя: перевірено будівель ", checked, ", перед ", ok_front, ", за ", ok_back)
	main.hero_sort_key(main.PLAYER_START)
	assert(main.faded.is_empty() or main.faded.keys().all(func(x): return x.modulate.a < 1.0), "будівля, що затуляє героя, не прозора")
	# назви вулиць і мінімапа
	var named := 0
	for l in main.city["labels"]:
		if main.street_at(Vector2(l[0], l[1])) != "":
			named += 1
	print("вулиць ", main.city["streets"].size(), ", підписів ", main.city["labels"].size(), ", з назвою під підписом ", named)
	assert(main.city["streets"].size() > 50 and named > main.city["labels"].size() * 0.8, "назви вулиць не визначаються")
	var ui6 = main.get_node("UI")
	ui6.minimap.toggle()
	assert(ui6.minimap.full and ui6.modal_open() and Game.in_dialogue, "повна карта не відкрилась")
	await frames(2)
	ui6.minimap.toggle()
	assert(not ui6.minimap.full and not Game.in_dialogue, "повна карта не закрилась")

	# 8. збереження і завантаження
	Game.bank = 7700
	p.global_position = main.PLAYER_START + Vector2(40, 0)
	var day_saved: int = Game.day
	Game.save_game()
	assert(Game.has_save(), "файл збереження не створився")
	var data: Dictionary = Game.load_save()
	assert(int(data["bank"]) == 7700, "банка не збереглась")
	Game.bank = 0
	Game.day = 99
	p.global_position = Vector2(300, 300)
	Game.apply_save(data)
	main.load_state(Game.pending_world)
	Game.pending_world = {}
	assert(Game.bank == 7700 and Game.day == day_saved, "глобальний стан не відновився")
	assert(p.global_position.distance_to(main.PLAYER_START + Vector2(40, 0)) < 1.0, "герой не на своєму місці")
	# старе збереження з хутора (координати поза містом) — герой лишається на місці
	main.load_state({"player": [-5000, -5000]})
	assert(p.global_position.distance_to(main.PLAYER_START + Vector2(40, 0)) < 1.0, "старе збереження викинуло героя за карту")
	# меню бачить збереження
	var menu2 = load("res://scenes/menu.tscn").instantiate()
	add_child(menu2)
	await frames(2)
	var first_text: String = menu2.main_box.get_child(0).text
	print("меню з сейвом: ", first_text)
	assert(first_text.begins_with("Продовжити"), "немає кнопки «Продовжити»")
	menu2._on_play()
	assert(Game.has_save() and menu2.new_btn.text.begins_with("Точно"), "нова гра має питати підтвердження")
	menu2.queue_free()
	await frames(2)
	print("збереження: ok")

	# 9. Нова Пошта
	var ui9 = main.get_node("UI")
	ui9.post_menu()
	assert(ui9.house_panel.visible and Game.in_dialogue, "меню пошти не відкрилось")
	ui9.close_house_menu()
	await frames(2)
	print("пошта: ok")

	# 10. онлайн-магазин, доставка, пікап
	var ui10 = main.get_node("UI")
	Game.bank = 30000
	Game.orders = []
	Game.home_items = []
	assert(not Game.buy_online("mavic"), "мавік не мав купитись без грошей")
	assert(Game.buy_online("armor") and Game.buy_online("boots") and Game.bank == 30000 - 18000 - 4500, "замовлення не пройшли")
	ui10._on_house_online()
	assert(ui10.online_panel.visible and Game.in_dialogue, "онлайн-магазин не відкрився")
	ui10.close_panels()
	await frames(3)
	assert(Game.arrived_count() == 0, "посилки прийшли миттєво")
	Game.hour += Game.DELIVERY_HOURS + 0.1
	await frames(3)
	assert(main.parcels.size() == 2, "посилки не з'явились на пошті")
	p.global_position = main.parcels[0].global_position + Vector2(0, 10)
	p._interact()
	p.global_position = main.parcels[0].global_position + Vector2(0, 10)
	p._interact()
	await frames(3)
	assert(Game.home_items.size() == 2 and main.parcels.is_empty(), "посилки не забрались")
	var car = get_tree().get_first_node_in_group("car")
	p.global_position = car.global_position + Vector2(0, 40)
	p._interact()
	assert(ui10.car_panel.visible, "меню пікапа не відкрилось")
	ui10._on_car_load()
	assert(ui10.load_panel.visible, "екран завантаження не відкрився")
	ui10._on_load_all()
	assert(Game.car_slots.count("") == Game.CAR_SLOTS - 2 and Game.home_items.is_empty(), "не завантажилось")
	ui10._on_slot(0)
	assert(Game.home_items.size() == 1, "слот не вивантажився")
	ui10._on_load_all()
	ui10.close_panels()
	await frames(3)
	var saved: Dictionary = Game.load_save()
	Game.save_game()
	saved = Game.load_save()
	assert(Array(saved["car_slots"]).count("armor") == 1 and Array(saved["car_slots"]).count("boots") == 1, "пікап не зберігся")
	print("онлайн-магазин і пікап: ok, банка ", Game.money(Game.bank))

	# 11. поїздка «В дорогу»
	Game.car_slots.fill("")
	for i in 6:
		Game.car_slots[i] = ["armor", "boots", "wheel", "mavic", "tyre", "armor"][i]
	var drive = load("res://scenes/drive.tscn").instantiate()
	add_child(drive)
	await frames(3)
	assert(drive.cargo.size() == 6, "вантаж не потрапив у поїздку")
	drive.mine_timer = 99999.0
	drive.lane_target = 1.0
	drive.lane_pos = 1.0
	drive.objects.append({"kind": "mine", "d": 1.4, "x": 1.0, "hit": false})
	await frames(40)
	assert(drive.cargo.size() < 6, "міна в нашій смузі не зачепила вантаж")
	var left: int = drive.cargo.size()
	drive.objects.append({"kind": "mine", "d": 1.4, "x": -1.0, "hit": false})
	await frames(40)
	assert(drive.cargo.size() == left, "міна в іншій смузі не мала зачепити")
	# керування через справжній шлях подій (як палець, мишка і клавіатура)
	var vs: Vector2 = drive.get_viewport_rect().size
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(vs.x * 0.2, vs.y * 0.6)
	tap.global_position = tap.position
	get_viewport().push_input(tap, true)  # координати вже в системі сцени
	assert(drive.lane_target == -1.0, "дотик зліва не перемикає смугу")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(vs.x * 0.8, vs.y * 0.6)
	get_viewport().push_input(touch, true)
	assert(drive.lane_target == 1.0, "дотик справа (екран) не перемикає смугу")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	key.keycode = KEY_A
	key.pressed = true
	get_viewport().push_input(key)
	assert(drive.lane_target == -1.0, "клавіша A не перемикає смугу")
	var arrow := InputEventKey.new()
	arrow.physical_keycode = KEY_RIGHT
	arrow.keycode = KEY_RIGHT
	arrow.pressed = true
	get_viewport().push_input(arrow)
	assert(drive.lane_target == 1.0, "стрілка вправо не перемикає смугу")
	await frames(20)
	assert(drive.lane_pos > 0.9, "машина не їде в обрану смугу")
	drive.elapsed = drive.DURATION - 0.01
	await frames(3)
	assert(drive.state == "win", "поїздка не завершилась перемогою")
	await frames(30)
	var dt0: int = Game.delivered_total
	Game.store_drive_result(drive.cargo)
	assert(Game.cargo_count() == 0 and Game.delivered_total == dt0 + left, "результат поїздки не записався")
	print("дорога: ok, довезено ", left, " з 6")
	drive.queue_free()
	await frames(2)

	# 12. аудит: виправлені баги
	var ui12 = main.get_node("UI")
	# меню пошти відкривається, коли стоїш біля вивіски
	p.global_position = main.POST + Vector2(0, 30)
	p._interact()
	assert(ui12.house_panel.visible, "біля пошти не відкривається меню")
	# сенсорні кнопки ховаються, коли відкрите меню
	var touch_ui = null
	for c in ui12.get_children():
		if c.has_method("release_all"):
			touch_ui = c
	await frames(2)
	assert(touch_ui.hidden_by_modal, "сенсорні кнопки не ховаються під меню")
	ui12.close_house_menu()
	await frames(3)
	assert(not touch_ui.hidden_by_modal, "сенсорні кнопки не повертаються")
	# діалог гортається дотиком по вікну
	Game.start_dialogue("Тест", PackedStringArray(["раз", "два"]))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	ui12._on_dialogue_click(click)
	assert(ui12.line_index == 1, "дотик не гортає діалог")
	ui12._on_dialogue_click(click)
	await frames(2)
	assert(not ui12.dialogue_panel.visible and not Game.in_dialogue, "діалог не закрився дотиком")
	# посилки: при першій синхронізації без повідомлення (не спамимо при кожному завантаженні)
	assert(main.parcels_synced, "посилки не синхронізувались")
	# зіпсоване/старе збереження не валить гру
	var broken := {"version": Game.SAVE_VERSION, "seeds": {"radish": 2, "banana": 5}, "produce": {"???": 1},
		"selected_seed": "banana", "home_items": ["armor", "tank"], "car_slots": ["mavic", "nope", null],
		"orders": [{"item": "boots", "arrive": 1.0}, {"item": "x"}, 5]}
	Game.apply_save(broken)
	assert(Game.home_items == ["armor"] and Game.car_slots[0] == "mavic" and Game.car_slots[1] == "" and Game.car_slots.size() == Game.CAR_SLOTS, "невідомі товари пройшли")
	assert(Game.orders.size() == 1, "зіпсовані замовлення пройшли")
	ui12._on_inventory_changed()  # HUD не падає на такому стані
	Game.pending_world = {}
	Game.return_note = ""
	print("аудит: ok")

	# 5. пауза
	var ui = main.get_node("UI")
	ui.toggle_pause()
	assert(get_tree().paused and ui.pause_panel.visible, "пауза не вмикається")
	ui.toggle_pause()
	assert(not get_tree().paused, "пауза не вимикається")
	Game.sfx("glass", p.global_position)
	print("SMOKE OK")
	get_tree().quit()
