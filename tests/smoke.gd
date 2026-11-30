extends Node
## Автотест: запускає гру і проганяє основні дії. Запуск:
##   godot --headless res://tests/smoke.tscn
## В кінці друкує "SMOKE OK" (або помилки).

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	# 0. головне меню
	var menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await frames(3)
	assert(menu.main_box.get_child_count() >= 3, "немає кнопок меню")
	var was: bool = Game.sound_on
	menu._on_sound()
	assert(Game.sound_on != was, "кнопка звуку не працює")
	menu._on_sound()
	print("меню: ok, кнопок ", menu.main_box.get_child_count())
	menu.queue_free()
	await frames(2)

	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(5)
	var p = get_tree().get_first_node_in_group("player")
	assert(p != null, "немає гравця")

	# 1. кидок банкою у слизня — по діагоналі, як при русі
	var s = get_tree().get_first_node_in_group("enemies")
	var hp_before: int = s.hp
	p.global_position = s.global_position - Vector2(60, 50)
	p.aim = Vector2(60, 50).normalized()
	p._start_throw()
	assert(p.sprite.frame == p.FRAME_WINDUP or p.pose_frame == p.FRAME_WINDUP, "немає замаху")
	await frames(40)
	var hit: bool = not is_instance_valid(s) or s.hp < hp_before
	print("кидок: влучив = ", hit)
	assert(hit, "баклажка не влучила у слизня")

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
	print("кадри ходьби: ", seen.keys())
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
	var npc = get_tree().get_first_node_in_group("npcs")
	npc.talk()
	assert(Game.gold >= 13 and Game.fish_value == 0, "дід не купив рибу")
	Game.end_dialogue()
	await frames(5)
	# 5. пауза
	var ui = main.get_node("UI")
	ui.toggle_pause()
	assert(get_tree().paused and ui.pause_panel.visible, "пауза не вмикається")
	ui.toggle_pause()
	assert(not get_tree().paused, "пауза не вимикається")
	Game.sfx("bark", p.global_position)
	print("SMOKE OK")
	get_tree().quit()
