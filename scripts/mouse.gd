extends Node2D
## Миша-злодюжка: вилазить з нори, біжить до грядки, гризе й краде урожай, тікає назад у нору.
## Від героя тікає. Влучив банкою — миша тікає назавжди, а вкрадене повертається тобі.

enum State { GO, NIBBLE, ESCAPE, WANDER }
const TEX := preload("res://assets/mouse.png")
const PRODUCE_TEX := preload("res://assets/produce.png")
const SPEED := 72.0
const SCARE_DIST := 70.0
const ACCEL := 420.0     # як швидко миша набирає/змінює швидкість (плавність)
const FLIP_SPEED := 10.0 # розвертаємо спрайт лише при явному русі вбік

var hole := Vector2.ZERO
var state := State.GO
var target := -1         # номер лунки
var loot := ""           # що вкрала
var timer := 0.0
var anim := 0.0
var vel := Vector2.ZERO
var scared := false
var sprite := Sprite2D.new()
var loot_icon := Sprite2D.new()

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("mice")
	sprite.texture = TEX
	sprite.hframes = 4
	sprite.offset = Vector2(0, -7)
	add_child(sprite)
	loot_icon.position = Vector2(0, -18)
	loot_icon.hide()
	add_child(loot_icon)
	_pick_target()

func _farm():
	return get_tree().get_first_node_in_group("farm")

func _pick_target() -> void:
	var farm = _farm()
	target = farm.pick_for_mouse() if farm else -1
	if target < 0:
		state = State.WANDER
		timer = randf_range(2.0, 4.0)
	else:
		state = State.GO

func _process(delta: float) -> void:
	anim += delta
	var hero = get_tree().get_first_node_in_group("player")
	var goal := position
	match state:
		State.GO:
			goal = _farm().plots[target]["center"]
			if position.distance_to(goal) < 4:
				state = State.NIBBLE
				timer = 1.4
		State.NIBBLE:
			timer -= delta
			if timer <= 0.0:
				loot = _farm().steal(target)
				if loot != "":
					var at := AtlasTexture.new()
					at.atlas = PRODUCE_TEX
					at.region = Rect2(Game.CROPS[loot]["idx"] * 16, 0, 16, 16)
					loot_icon.texture = at
					loot_icon.show()
					Game.sfx("squeak", global_position)
				state = State.ESCAPE
		State.WANDER:
			timer -= delta
			goal = hole + Vector2(sin(anim * 0.7) * 60, cos(anim * 0.5) * 30)
			if timer <= 0.0:
				state = State.ESCAPE
		State.ESCAPE:
			goal = hole
			if position.distance_to(hole) < 4:
				if loot != "":
					Game.show_toast("Миша поцупила: %s!" % Game.CROPS[loot]["short"])
				queue_free()
				return
	# герой поруч — миша кидає все і тікає в нору (з тим, що встигла вкрасти)
	if hero and state != State.ESCAPE and position.distance_to(hero.global_position) < SCARE_DIST:
		state = State.ESCAPE
		scared = true
		goal = hole
		Game.sfx("squeak", global_position)
	var dir := position.direction_to(goal) if position.distance_to(goal) > 2.0 else Vector2.ZERO
	if state == State.NIBBLE:
		dir = Vector2.ZERO
	var speed := SPEED * (1.4 if scared else 1.0)
	# плавний рух: швидкість змінюється поступово, без ривків щокадру
	vel = vel.move_toward(dir * speed, ACCEL * delta)
	position += vel * delta
	if vel.x > FLIP_SPEED:
		sprite.flip_h = false
	elif vel.x < -FLIP_SPEED:
		sprite.flip_h = true
	if state == State.NIBBLE:
		sprite.frame = 2 + int(anim * 8) % 2
	elif vel.length() > 5.0:
		sprite.frame = int(anim * 12) % 2
	else:
		sprite.frame = 0

func take_damage(_amount: int, from_dir: Vector2) -> void:
	Game.sfx("squeak", global_position)
	Game.mice_caught += 1
	if loot != "":
		Game.add_item("produce", loot, 1)
		Game.show_toast("Відбив у миші: %s!" % Game.CROPS[loot]["short"])
	else:
		Game.show_toast("Мишу прогнано! (%d)" % Game.mice_caught)
	var coin_scene: PackedScene = load("res://scenes/coin.tscn")
	var coin: Node2D = coin_scene.instantiate()
	coin.position = position + from_dir * 6
	get_parent().call_deferred("add_child", coin)
	remove_from_group("enemies")
	queue_free()
