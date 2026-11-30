extends Node
## Автотест: запускає гру і проганяє основні дії. Запуск:
##   godot --headless res://tests/smoke.tscn
## В кінці друкує "SMOKE OK" (або помилки).

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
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
	p._reel_in()
	await frames(40)
	print("улов: ", Game.fish_count, " риб на ", Game.fish_value, " золота")
	assert(p.fishing == p.Fishing.NONE, "вудка не змоталась")
	assert(not p.rod.visible, "вудка не схована")

	# 3. розмова з дідом і продаж риби
	Game.fish_count = 2
	Game.fish_value = 13
	var npc = get_tree().get_first_node_in_group("npcs")
	npc.talk()
	assert(Game.gold >= 13 and Game.fish_value == 0, "дід не купив рибу")
	Game.end_dialogue()
	await frames(5)
	print("SMOKE OK")
	get_tree().quit()
