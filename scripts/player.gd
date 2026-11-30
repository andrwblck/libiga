extends CharacterBody2D
## Гравець: рух у 4 напрямках, атака мечем, взаємодія з NPC.

@export var speed := 110.0
@export var max_hp := 6
@export var attack_range := 28.0
@export var attack_damage := 1

# кадри в assets/player.png
const FRAME_IDLE := 0
const FRAMES_WALK := [1, 2]
const FRAMES_FLEX := [3, 4, 5]

var hp := max_hp
var facing := Vector2.DOWN
var anim_time := 0.0
var attack_cooldown := 0.0
var invincible := 0.0
var knockback := Vector2.ZERO
var flex_time := 0.0
var flex_frame := 3

@onready var sprite: Sprite2D = $Sprite
@onready var slash: Sprite2D = $Slash

func _ready() -> void:
	hp = max_hp
	Game.hp_changed.emit(hp, max_hp)

func _physics_process(delta: float) -> void:
	attack_cooldown = max(attack_cooldown - delta, 0.0)
	flex_time = max(flex_time - delta, 0.0)
	invincible = max(invincible - delta, 0.0)
	sprite.visible = invincible <= 0.0 or int(invincible * 20) % 2 == 0

	var input := Vector2.ZERO
	if not Game.in_dialogue:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	velocity = input * speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 600 * delta)
	move_and_slide()

	if input != Vector2.ZERO:
		# напрямок погляду — по більшій осі
		facing = Vector2(signf(input.x), 0) if absf(input.x) > absf(input.y) else Vector2(0, signf(input.y))
		anim_time += delta
	else:
		anim_time = 0.0
	_update_sprite()

func _unhandled_input(event: InputEvent) -> void:
	if Game.in_dialogue:
		return
	if event.is_action_pressed("attack") and attack_cooldown <= 0.0:
		get_viewport().set_input_as_handled()
		_attack()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_interact()

func _update_sprite() -> void:
	# малюнки дивляться праворуч; для руху вліво дзеркалимо
	if facing.x != 0:
		sprite.flip_h = facing.x < 0
	if flex_time > 0.0:
		sprite.frame = flex_frame
	elif anim_time > 0.0:
		sprite.frame = FRAMES_WALK[int(anim_time * 6) % 2]
	else:
		sprite.frame = FRAME_IDLE

func _attack() -> void:
	attack_cooldown = 0.35
	flex_time = 0.25
	flex_frame = FRAMES_FLEX.pick_random()
	var hit_point := global_position + facing * 22
	slash.position = facing * 22 + Vector2(0, -10)
	slash.rotation = facing.angle() + PI / 4
	slash.visible = true
	get_tree().create_timer(0.12).timeout.connect(func(): slash.visible = false)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy = e
		if enemy.global_position.distance_to(hit_point) < attack_range:
			enemy.take_damage(attack_damage, facing)

func _interact() -> void:
	for n in get_tree().get_nodes_in_group("npcs"):
		var npc = n
		if npc.global_position.distance_to(global_position) < 44:
			npc.talk()
			return

func take_damage(amount: int, from_dir: Vector2) -> void:
	if invincible > 0.0:
		return
	hp -= amount
	invincible = 1.0
	knockback = from_dir.normalized() * 240
	Game.hp_changed.emit(hp, max_hp)
	if hp <= 0:
		Game.restart()

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	Game.hp_changed.emit(hp, max_hp)
