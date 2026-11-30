extends CharacterBody2D
## Пес-чау-чау: сам бігає по карті, сідає, гавкає, іноді підбігає до героя.
## Героя можна підняти на плечі (E поруч) і опустити (ще раз E).

enum State { IDLE, RUN, SIT, BARK }
const FRAMES := {
	State.IDLE: [0, 1, 2],
	State.RUN: [3, 4, 5, 6],
	State.SIT: [7, 8],
	State.BARK: [9, 10, 11],
}
const FPS := {State.IDLE: 3.0, State.RUN: 10.0, State.SIT: 2.0, State.BARK: 8.0}

@export var run_speed := 75.0

var state := State.IDLE
var state_time := 0.0
var anim := 0.0
var dir := Vector2.ZERO
var carried := false

@onready var sprite: Sprite2D = $Sprite
@onready var shape: CollisionShape2D = $Collision

func _ready() -> void:
	_next_state()

func _physics_process(delta: float) -> void:
	state_time -= delta
	anim += delta
	if state_time <= 0.0:
		_next_state()
	velocity = dir * run_speed if state == State.RUN else Vector2.ZERO
	move_and_slide()
	if state == State.RUN and get_slide_collision_count() > 0:
		dir = dir.bounce(get_slide_collision(0).get_normal()).normalized()
	if absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0
	var frames: Array = FRAMES[state]
	var i := int(anim * FPS[state])
	if state == State.BARK:
		i = mini(i, frames.size() - 1)
	sprite.frame = frames[i % frames.size()]

func _next_state() -> void:
	anim = 0.0
	var player = get_tree().get_first_node_in_group("player")
	var r := randf()
	if player and player.visible and global_position.distance_to(player.global_position) < 200 and r < 0.3:
		# біжить до героя
		state = State.RUN
		dir = global_position.direction_to(player.global_position)
		state_time = maxf(0.3, (global_position.distance_to(player.global_position) - 40.0) / run_speed)
	elif r < 0.6:
		state = State.RUN
		dir = Vector2.from_angle(randf() * TAU)
		state_time = randf_range(1.0, 2.5)
	elif r < 0.78:
		state = State.SIT
		state_time = randf_range(2.0, 4.0)
	elif r < 0.9:
		state = State.BARK
		state_time = 0.8
		Game.sfx("bark", global_position)
	else:
		state = State.IDLE
		state_time = randf_range(1.0, 2.5)

func pick_up() -> void:
	carried = true
	hide()
	shape.set_deferred("disabled", true)
	process_mode = Node.PROCESS_MODE_DISABLED

func put_down(at: Vector2) -> void:
	carried = false
	global_position = at
	show()
	shape.set_deferred("disabled", false)
	process_mode = Node.PROCESS_MODE_INHERIT
	state = State.BARK  # радіє, що на землі
	state_time = 0.8
	Game.sfx("bark", global_position)
	anim = 0.0
