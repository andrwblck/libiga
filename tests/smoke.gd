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

	# 1. кидок баклажкою у слизня
	var s = get_tree().get_first_node_in_group("enemies")
	var hp_before: int = s.hp
	p.global_position = s.global_position - Vector2(70, 0)
	p.facing = Vector2.RIGHT
	p._throw_bottle()
	await frames(40)
	var hit: bool = not is_instance_valid(s) or s.hp < hp_before
	print("кидок: влучив = ", hit)
	assert(hit, "баклажка не влучила у слизня")

	# 2. риболовля
	var pond = get_tree().get_first_node_in_group("water")
	p.global_position = pond.global_position + Vector2(0, pond.ay * 1.1)
	p._interact()
	assert(p.fishing == p.Fishing.WAITING, "не почалась риболовля")
	p.fish_timer = 0.01
	await frames(3)
	assert(p.fishing == p.Fishing.BITE, "немає клювання")
	p._reel_in()
	print("улов: ", Game.fish_count, " риб на ", Game.fish_value, " золота")
	assert(p.fishing == p.Fishing.NONE, "вудка не змоталась")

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
