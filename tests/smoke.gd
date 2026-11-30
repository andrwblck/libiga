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
	main.mouse_timer = 99999.0  # у тесті мишей запускаємо вручну
	var p = get_tree().get_first_node_in_group("player")
	assert(p != null, "немає гравця")

	# 1. кидок банкою в мишу — по діагоналі, як при русі
	assert(get_tree().get_nodes_in_group("enemies").is_empty(), "на старті не має бути мишей (город порожній)")
	var s = main.spawn_mouse(Vector2(1600, 1000))
	s.set_process(false)  # стоїть на місці, щоб перевірити влучання
	var caught0: int = Game.mice_caught
	p.global_position = s.global_position - Vector2(60, 50)
	p.aim = Vector2(60, 50).normalized()
	p._start_throw()
	assert(p.sprite.frame == p.FRAME_WINDUP or p.pose_frame == p.FRAME_WINDUP, "немає замаху")
	await frames(40)
	var hit: bool = not is_instance_valid(s) and Game.mice_caught == caught0 + 1
	print("кидок: влучив = ", hit)
	assert(hit, "банка не влучила в мишу")

	# 2. риболовля
	var pond = get_tree().get_first_node_in_group("water")
	# стоїмо на східному березі — вода зліва, герой має розвернутись і закинути вліво
	p.global_position = pond.global_position + Vector2(pond.ax * 1.12, 0)
	p._interact()
	assert(p.fishing == p.Fishing.CASTING, "не почався закид")
	assert(p.rod.visible, "немає вудки")
	await frames(70)
	assert(p.fishing == p.Fishing.WAITING, "поплавок не долетів")
	var pd: float = pond.water_distance(p.bobber.position)
	print("поплавок у воді: d = ", pd, ", від гравця ", p.bobber.position.distance_to(p.global_position), " px")
	assert(pd < 0.95, "поплавок не у воді")
	var tip: Vector2 = p._rod_tip()
	print("кінчик вудки: ", tip - p.global_position)
	assert(tip.x < p.global_position.x - 10, "вудка дивиться не на воду")
	assert(p.bobber.position.x < p.global_position.x, "поплавок не з того боку")
	p.fish_timer = 0.01
	await frames(3)
	assert(p.fishing == p.Fishing.BITE, "немає клювання")
	var before: int = Game.fish_count
	p._reel_in()  # підсічка
	assert(p.fishing == p.Fishing.FIGHT and p.minigame != null, "не почалось виважування")
	print("на гачку: ", p.hooked["name"], ", складність ", p.hooked["difficulty"])
	# граємо як людина: тримаємо зону під рибою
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
	p.global_position = pond.global_position + Vector2(pond.ax * 1.12, 0)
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
	assert(p.fishing == p.Fishing.NONE, "після програшу вудка не змоталась")
	print("програш: ok")
	print("улов: ", Game.fish_count, " риб на ", Game.fish_value, " золота")
	assert(p.fishing == p.Fishing.NONE, "вудка не змоталась")
	assert(not p.rod.visible, "вудка не схована")

	# 3. пес: підняти на плечі, пройтись, опустити
	var dog = get_tree().get_first_node_in_group("dog")
	assert(dog != null, "немає пса")
	p.global_position = dog.global_position + Vector2(-20, 0)
	p._interact()
	assert(p.carrying_dog == dog and not dog.visible, "пес не піднявся")
	await frames(2)
	assert(p.sprite.frame == p.FRAME_CARRY, "немає кадру з псом на плечах")
	Input.action_press("move_right")
	await frames(10)
	Input.action_release("move_right")
	assert(p.sprite.frame in p.FRAMES_CARRY_WALK or p.sprite.frame == p.FRAME_CARRY, "немає ходьби з псом")
	# ходьба без пса: кадри мають мінятися (ноги рухаються)
	var seen := {}
	p._interact()
	Input.action_press("move_left")
	for i in 40:
		await get_tree().physics_frame
		seen[p.sprite.frame] = true
	Input.action_release("move_left")
	print("кадри ходьби: ", seen.keys(), ", кроків: ", p.steps_played, " (", p.last_surface, ")")
	assert(p.steps_played >= 2, "немає звуку кроків")
	# поверхні: бруківка, тераса, сніг
	assert(main.surface_at(Vector2(39 * 32 + 16, 24 * 32)) == "stone", "бруківка не визначається")
	assert(main.surface_at(main.HOUSE_BASE + Vector2(0, 40)) == "wood", "тераса не визначається")
	assert(main.surface_at(Vector2(200, 1400)) == "snow", "сніг не визначається")
	assert(seen.size() >= 4, "ноги не рухаються")
	p._interact()  # знову взяти пса, щоб далі перевірити опускання
	if p.carrying_dog == null:
		p.global_position = dog.global_position + Vector2(-20, 0)
		p._interact()
	p._interact()
	assert(p.carrying_dog == null and dog.visible, "пес не опустився")
	await frames(30)
	print("пес: підняв і опустив, зараз стан ", dog.state)

	# 4. розмова з дідом і продаж риби
	Game.fish_count = 2
	Game.fish_value = 13
	var npc
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			npc = n
	npc.talk()
	assert(Game.gold >= 13 and Game.fish_value == 0, "дід не купив рибу")
	Game.end_dialogue()
	await frames(5)
	# 6. город: повний цикл
	var farm = get_tree().get_first_node_in_group("farm")
	assert(farm != null and farm.plots.size() == 18, "немає городу")
	assert(farm.action_for(0) == "till", "лунка не починається зі скопування")
	assert(farm.do_action(0) == "hoe" and farm.plots[0]["tilled"], "не скопалось")
	Game.selected_seed = "radish"
	var s0: int = Game.seeds["radish"]
	assert(farm.do_action(0) == "hand" and farm.plots[0]["crop"] == "radish", "не посадилось")
	assert(Game.seeds.get("radish", 0) == s0 - 1, "насіння не витратилось")
	Game.water = 0
	assert(farm.action_for(0) == "water" and farm.do_action(0) == "none", "полилось без води")
	p.global_position = farm.BARREL + Vector2(0, 22)
	assert(farm.interact(p) == "can" and Game.water == Game.CAN_MAX, "не набралась вода")
	assert(farm.do_action(0) == "can" and farm.plots[0]["watered"], "не полилось")
	assert(farm.action_for(0) == "wait", "полита лунка має чекати")
	Game.new_day()
	print("після ночі: ", farm.plots[0])
	assert(farm.is_ripe(farm.plots[0]), "редиска «18 днів» не вродила за ніч")
	var guard := 0
	while farm.action_for(0) != "harvest" and guard < 3:  # раптом бур'ян
		farm.do_action(0)
		guard += 1
	assert(farm.do_action(0) == "hand" and Game.produce.get("radish", 0) == 3, "не зібралось")
	# бур'ян і жук блокують ріст
	farm.do_action(1)
	Game.seeds["potato"] = 1
	Game.selected_seed = "potato"
	farm.do_action(1)
	farm.plots[1]["weeds"] = true
	farm.plots[1]["watered"] = true
	Game.new_day()
	assert(farm.plots[1]["growth"] == 0, "з бур'яном не має рости")
	farm.plots[1]["weeds"] = true
	farm.plots[1]["pest"] = true
	assert(farm.do_action(1) == "spray" and farm.do_action(1) == "hand", "жук/бур'ян не прибрались")
	# анімації інструментів
	for t in ["hoe", "can", "spray", "hand"]:
		p.use_tool(t)
		await frames(60)
	assert(not p.tool.visible and p.tool_time <= 0.0, "інструмент не сховався")
	# магазин Баби Галі
	var ui0 = main.get_node("UI")
	ui0.open_shop()
	assert(ui0.shop.visible and Game.in_dialogue, "магазин не відкрився")
	var g0: int = Game.gold
	ui0.shop_sell()
	assert(Game.gold == g0 + 3 * Game.CROPS["radish"]["sell"], "урожай не продався")
	var c0: int = Game.seeds.get("cucumber", 0)
	ui0._on_buy("cucumber")
	assert(Game.seeds.get("cucumber", 0) == c0 + 1, "насіння не купилось")
	ui0.close_shop()
	await frames(3)
	assert(not Game.in_dialogue, "магазин не закрився")
	# сон
	var d0: int = Game.day
	Game.hour = 12.0
	ui0.sleep()
	assert(Game.day == d0, "вдень не можна спати")
	Game.hour = 19.0
	ui0.sleep()
	await frames(180)
	assert(Game.day == d0 + 1 and not Game.in_dialogue, "сон не спрацював")
	print("город: ok, день ", Game.day, ", золото ", Game.gold)

	# 7. миша краде з грядки і тікає в нору
	var farm2 = get_tree().get_first_node_in_group("farm")
	farm2.plots[5]["tilled"] = true
	farm2.plots[5]["crop"] = "cucumber"
	farm2.plots[5]["growth"] = 2
	farm2._refresh(5)
	for i in farm2.plots.size():
		if i != 5:
			farm2.plots[i]["crop"] = ""
	p.global_position = Vector2(1800, 1300)  # герой далеко — не лякає
	var thief = main.spawn_mouse(main.MOUSE_HOLES[1])
	assert(thief.target == 5, "миша не пішла до огірка")
	var steps2 := 0
	while is_instance_valid(thief) and steps2 < 3000:
		await get_tree().process_frame
		steps2 += 1
	print("миша: вкрала і втекла за ", steps2, " кадрів")
	assert(not is_instance_valid(thief) and farm2.plots[5]["crop"] == "", "миша не вкрала")
	# миша не має «крутитись»: рахуємо розвороти спрайта, поки герой ганяє її
	var m3 = main.spawn_mouse(main.MOUSE_HOLES[0])
	m3.state = m3.State.WANDER
	m3.timer = 5.0
	var flips := 0
	var last_flip: bool = m3.sprite.flip_h
	for k in 180:
		if not is_instance_valid(m3):
			break
		p.global_position = m3.global_position + Vector2(cos(k * 0.05) * 60.0, sin(k * 0.05) * 60.0)
		await get_tree().process_frame
		if is_instance_valid(m3) and m3.sprite.flip_h != last_flip:
			flips += 1
			last_flip = m3.sprite.flip_h
	print("миша: розворотів за 3 с — ", flips)
	assert(flips <= 6, "миша смикається / крутиться")
	if is_instance_valid(m3):
		m3.queue_free()
	# Бурчун дає нагороду за мишей
	var grouch
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("npc_name") == "Бурчун":
			grouch = n
	assert(grouch != null, "немає Бурчуна")
	Game.mice_caught = grouch.GOAL
	var gold0: int = Game.gold
	grouch.talk()
	Game.end_dialogue()
	assert(grouch.quest_done and Game.gold == gold0 + grouch.reward, "Бурчун не дав нагороду")

	# 8. збереження і завантаження
	var farm3 = get_tree().get_first_node_in_group("farm")
	Game.gold = 77
	Game.seeds["watermelon"] = 2
	farm3.plots[3]["tilled"] = true
	farm3.plots[3]["crop"] = "tomato"
	farm3.plots[3]["growth"] = 2
	farm3.plots[3]["weeds"] = true
	p.global_position = Vector2(1500, 1100)
	var day_saved: int = Game.day
	Game.save_game()
	assert(Game.has_save(), "файл збереження не створився")
	var data: Dictionary = Game.load_save()
	assert(int(data["gold"]) == 77, "золото не збереглось")
	# псуємо стан
	Game.gold = 0
	Game.seeds.erase("watermelon")
	Game.day = 99
	farm3.plots[3]["crop"] = ""
	farm3._refresh(3)
	p.global_position = Vector2(300, 300)
	# завантажуємо
	Game.apply_save(data)
	main.load_state(Game.pending_world)
	Game.pending_world = {}
	assert(Game.gold == 77 and Game.seeds.get("watermelon", 0) == 2 and Game.day == day_saved, "глобальний стан не відновився")
	assert(farm3.plots[3]["crop"] == "tomato" and farm3.plots[3]["growth"] == 2 and farm3.plots[3]["weeds"], "город не відновився")
	assert(p.global_position.distance_to(Vector2(1500, 1100)) < 1.0, "герой не на своєму місці")
	assert(typeof(Game.seeds["watermelon"]) == TYPE_INT, "числа мають бути цілими")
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

	# 9. хата і стрім
	var ui9 = main.get_node("UI")
	ui9.house_menu()
	assert(ui9.house_panel.visible and Game.in_dialogue, "меню хати не відкрилось")
	ui9.close_house_menu()
	await frames(2)
	var stream = load("res://scenes/stream.tscn").instantiate()
	add_child(stream)
	await frames(3)
	print("стрім: сцена живе, чат ", stream.chat_rect(), " лайк ", stream.like_center(), " бан ", stream.ban_center())
	stream.spawn_timer = 99999.0
	stream.donate_timer = 99999.0
	var g9: int = Game.bank
	Game.reputation = 50
	var good = stream.spawn_message(true)
	stream.judge(good, true)
	assert(Game.bank == g9 + stream.LIKE_COINS and Game.reputation == 51, "лайк нормального коменту не дав грошей на банку")
	var bad = stream.spawn_message(false)
	stream.judge(bad, true)
	assert(Game.reputation == 51 - stream.WRONG_REP and stream.combo == 0, "лайк токсика мав зняти репутацію")
	# перетягування мишкою/пальцем: токсичний коментар — на БАН
	var toxic = stream.spawn_message(false)
	await frames(30)
	var start: Vector2 = toxic["pos"] + Vector2(20, 10)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = start
	stream._input(ev)
	assert(stream.dragging == toxic, "коментар не береться")
	var mv := InputEventMouseMotion.new()
	mv.position = stream.ban_center() + Vector2(20, 10) - Vector2(stream.msg_w(), stream.MSG_H) / 2.0  # центр коментаря над кнопкою
	stream._input(mv)
	await frames(2)
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = mv.position
	var g10: int = Game.bank
	stream._input(rel)
	assert(Game.bank == g10 + stream.BAN_COINS and not stream.messages.has(toxic), "перетягування на БАН не спрацювало")
	# пропущений токсик
	await frames(2)
	var rep0: int = Game.reputation
	var missed = stream.spawn_message(false)
	missed["age"] = 999.0
	await frames(2)
	assert(Game.reputation == rep0 - stream.MISSED_TOXIC_REP, "пропущений токсик без штрафу")
	Game.store_stream_result()
	assert(int(Game.load_save().get("reputation", -1)) == Game.reputation, "репутація не збереглась")
	# стрімер — персонаж: реагує головою (перевіряємо ДО видалення сцени)
	stream._react_bad()
	await frames(4)
	assert(absf(stream.shake_rot) > 0.01, "стрімер не реагує на помилку")
	stream._react_good()
	await frames(4)
	assert(stream.nod > 0.0, "стрімер не киває")
	print("стрім: ok, репутація ", Game.reputation, ", золото ", Game.gold)
	stream.queue_free()
	await frames(2)

	# 10. онлайн-магазин, доставка, пікап
	var ui10 = main.get_node("UI")
	get_tree().get_first_node_in_group("dog").global_position = Vector2(600, 900)  # пес бігає випадково — хай не крутиться під ногами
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
	assert(main.parcels.size() == 2, "посилки не з'явились біля хати")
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
	var farm12 = get_tree().get_first_node_in_group("farm")
	# банка перелітає низький паркан і влучає в мишу на городі
	var inside = main.spawn_mouse(Vector2(900, 600))
	inside.set_process(false)
	var caught12: int = Game.mice_caught
	p.global_position = Vector2(900, 700)   # за парканом, під хвірткою… трохи збоку
	p.global_position = Vector2(860, 690)
	p.aim = (inside.global_position - p.global_position).normalized()
	p.attack_cooldown = 0.0
	p._start_throw()
	await frames(50)
	assert(Game.mice_caught == caught12 + 1, "банка не перелетіла паркан")
	# E діє на найближче: пес, що підбіг, не перебиває двері…
	var dog12 = get_tree().get_first_node_in_group("dog")
	var door12 = get_tree().get_first_node_in_group("door")
	p.global_position = door12.global_position + Vector2(0, 20)
	dog12.global_position = p.global_position + Vector2(30, 0)
	p._interact()
	assert(ui12.house_panel.visible and p.carrying_dog == null, "пес перебив двері")
	ui12.close_house_menu()
	await frames(3)
	# …а пес упритул береться на руки навіть біля дверей
	p.global_position = door12.global_position + Vector2(0, 40)
	dog12.global_position = p.global_position + Vector2(6, 0)
	p._interact()
	assert(p.carrying_dog == dog12 and not ui12.house_panel.visible, "пес упритул не піднявся")
	p._interact()
	await frames(3)
	assert(p.carrying_dog == null, "пес не опустився")
	# меню хати відкривається з краю тераси (не тільки впритул до дверей)
	dog12.global_position = Vector2(400, 400)  # пес бігає де завгодно — відводимо, щоб тест не залежав від випадку
	p.global_position = main.HOUSE_BASE + Vector2(0, 52)
	p._interact()
	assert(ui12.house_panel.visible, "з тераси не відкривається меню хати")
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
	assert(Game.selected_seed == "radish" and not Game.seeds.has("banana") and Game.produce.is_empty(), "невідомі культури пройшли")
	assert(Game.home_items == ["armor"] and Game.car_slots[0] == "mavic" and Game.car_slots[1] == "" and Game.car_slots.size() == Game.CAR_SLOTS, "невідомі товари пройшли")
	assert(Game.orders.size() == 1, "зіпсовані замовлення пройшли")
	ui12._on_inventory_changed()  # HUD не падає на такому стані
	Game.pending_world = {}
	# підсумок після стріму замість «Прогрес завантажено»
	Game.return_note = ""
	# 13. шафа з подарунками: відкривається з меню хати, гортається, торкання вибирає річ, «Назад» — у меню хати
	Game.in_dialogue = false
	Game.home_items = ["tyre", "tyre", "armor"]
	ui12.house_menu()
	ui12._on_house_wardrobe()
	await frames(2)
	var w_wr = ui12.wardrobe
	assert(w_wr.visible and not ui12.house_panel.visible and ui12.modal_open(), "шафа не відкрилась")
	assert(w_wr.max_scroll() > 0.0, "шафу нема куди гортати")
	var w_tyre_i: int = w_wr.ITEMS.find("tyre")
	var w_tap_at: Vector2 = w_wr._cell_rect(w_tyre_i).get_center()
	var w_press := InputEventMouseButton.new()
	w_press.button_index = MOUSE_BUTTON_LEFT
	w_press.pressed = true
	w_press.position = w_tap_at
	w_wr._gui_input(w_press)
	var w_up := w_press.duplicate()
	w_up.pressed = false
	w_wr._gui_input(w_up)
	assert(w_wr.selected == w_tyre_i and w_wr._info("tyre").begins_with("Вдома: 2"), "торкання не вибрало шину: size %s, клітинка %s, вибрано %d, %s" % [w_wr.size, w_wr._cell_rect(w_tyre_i), w_wr.selected, w_wr._info("tyre")])
	w_wr._gui_input(w_press)
	var w_mv := InputEventMouseMotion.new()
	w_mv.relative = Vector2(0, -120)
	w_mv.position = w_tap_at + Vector2(0, -120)
	w_wr._gui_input(w_mv)
	w_wr._gui_input(w_up)
	await frames(2)
	assert(w_wr.scroll > 50.0 and w_wr.selected == w_tyre_i, "шафа не гортається пальцем")
	w_wr.close()
	await frames(2)
	assert(not w_wr.visible and ui12.house_panel.visible, "з шафи не повертається в меню хати")
	ui12.close_house_menu()
	await frames(3)
	Game.home_items = []
	# подарунок з власною картинкою: фігурка в коробці стоїть у шафі й зберігається
	var w_gift: Texture2D = w_wr._tex("woody_pop")
	assert(w_gift != null and w_gift.get_size() == Vector2(36, 48), "нема картинки фігурки")
	Game.gifts = Game.START_GIFTS.duplicate()
	Game.save_game()
	Game.gifts = {}
	Game.apply_save(Game.load_save())
	assert(int(Game.gifts.get("woody_pop", 0)) == 1 and w_wr._have("woody_pop") == 1, "подарунок не зберігся")
	for w_id in Game.START_GIFTS:  # кожен подарунок має картинку і стоїть у шафі
		assert(w_wr._tex(w_id) != null and w_wr.ITEMS.has(w_id), "подарунок %s без картинки чи не в шафі" % w_id)
	# старе збереження (була тільки фігурка) отримує нові книги один раз
	Game.apply_save({"gifts": {"woody_pop": 1}})
	assert(Game.gifts.get("book_misha", 0) == 1 and Game.gifts.get("woody_pop", 0) == 1, "нові книги не дійшли в старе збереження")
	Game.gifts.erase("book_misha")
	Game.save_game()
	Game.apply_save(Game.load_save())
	assert(not Game.gifts.has("book_misha"), "виданий подарунок повернувся сам")
	Game.gifts = Game.START_GIFTS.duplicate()
	Game.gifts_granted = Game.START_GIFTS.keys()
	print("шафа: ok, прокрутка ", int(w_wr.scroll), " з ", int(w_wr.max_scroll()))
	print("аудит: ok")

	# 5. пауза
	var ui = main.get_node("UI")
	ui.toggle_pause()
	assert(get_tree().paused and ui.pause_panel.visible, "пауза не вмикається")
	ui.toggle_pause()
	assert(not get_tree().paused, "пауза не вимикається")
	Game.sfx("bark", p.global_position)
	print("SMOKE OK")
	get_tree().quit()
