extends Node2D
## Порожня скляна банка, яку кидає герой. Летить дугою, крутиться,
## б'є мишей поруч і розбивається на скалки. Через низький паркан городу перелітає.

const TEX := preload("res://assets/jar.png")
const SPEED := 300.0
const MAX_DIST := 230.0
const HIT_RADIUS := 22.0   # наскільки близько до миші — і це влучання
const DAMAGE := 1
const START_HEIGHT := 23.0 # банка вилітає з руки, а не з-під ніг

var dir := Vector2.RIGHT
var travelled := 0.0
var sprite := Sprite2D.new()
var ray := RayCast2D.new()

func _ready() -> void:
	sprite.texture = TEX
	sprite.position = Vector2(0, -START_HEIGHT)
	add_child(sprite)
	# промінь уперед — щоб банка билась об будинок, машину, дерева (шар 1; паркан на шарі 5 — перелітає)
	ray.collision_mask = 1
	ray.target_position = dir * 12
	add_child(ray)

func _physics_process(delta: float) -> void:
	var step := SPEED * delta
	position += dir * step
	travelled += step
	var t := travelled / MAX_DIST
	# дуга: трохи вгору, потім вниз до землі
	sprite.position.y = -START_HEIGHT - 10.0 * sin(t * PI) + 18.0 * t * t
	sprite.rotation += 16.0 * delta * signf(dir.x if dir.x != 0 else 1.0)

	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy = e
		if enemy.global_position.distance_to(global_position) < HIT_RADIUS:
			enemy.take_damage(DAMAGE, dir)
			_shatter()
			return
	if ray.is_colliding() or travelled >= MAX_DIST:
		_shatter()

func _shatter() -> void:
	set_physics_process(false)
	Game.sfx("glass", global_position)
	sprite.hide()
	var p := CPUParticles2D.new()
	p.position = sprite.position
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 130.0
	p.gravity = Vector2(0, 420)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = Color(0.85, 0.96, 1.0, 0.9)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(queue_free)
