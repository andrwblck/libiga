extends CharacterBody2D
## Ворог-слиз: блукає, переслідує гравця поруч, кусає при дотику.

@export var speed := 50.0
@export var max_hp := 2
@export var sight := 130.0
@export var gold_drop := 3

var hp := max_hp
var wander_dir := Vector2.ZERO
var wander_timer := 0.0
var knockback := Vector2.ZERO
var anim := 0.0

@onready var sprite: Sprite2D = $Sprite

func _ready() -> void:
	hp = max_hp
	anim = randf()

func _physics_process(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")
	var dir := Vector2.ZERO
	if player and global_position.distance_to(player.global_position) < sight:
		dir = global_position.direction_to(player.global_position)
		if global_position.distance_to(player.global_position) < 20:
			player.take_damage(1, dir)
	else:
		wander_timer -= delta
		if wander_timer <= 0.0:
			wander_timer = randf_range(1.0, 2.5)
			wander_dir = Vector2.from_angle(randf() * TAU) if randf() > 0.3 else Vector2.ZERO
		dir = wander_dir * 0.5

	if Game.in_dialogue:
		dir = Vector2.ZERO
	velocity = dir * speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 750 * delta)
	move_and_slide()

	anim += delta * 3
	sprite.frame = int(anim) % 2

func take_damage(amount: int, from_dir: Vector2) -> void:
	hp -= amount
	Game.sfx("hit", global_position)
	knockback = from_dir * 280
	sprite.modulate = Color(3, 3, 3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if hp <= 0:
		_die()

func _die() -> void:
	Game.sfx("slime_die", global_position)
	var coin_scene: PackedScene = load("res://scenes/coin.tscn")
	for i in gold_drop:
		var coin: Node2D = coin_scene.instantiate()
		coin.position = position + Vector2(randf_range(-12, 12), randf_range(-12, 12))
		get_parent().call_deferred("add_child", coin)
	remove_from_group("enemies")
	queue_free()
