extends Area2D
## Пуста 2-літрова баклажка, яку кидає герой. Летить, крутиться, б'є ворогів і падає на землю.

const TEX := preload("res://assets/bottle.png")
const SPEED := 280.0
const MAX_DIST := 220.0
const DAMAGE := 1

var dir := Vector2.RIGHT
var travelled := 0.0
var flying := true
var sprite := Sprite2D.new()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4  # світ і вороги
	sprite.texture = TEX
	sprite.position = Vector2(0, -20)  # летить на висоті руки
	add_child(sprite)
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7.0
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if not flying:
		return
	var step := SPEED * delta
	position += dir * step
	travelled += step
	sprite.rotation += 14.0 * delta
	# в кінці польоту баклажка опускається до землі
	sprite.position.y = -20.0 + 18.0 * pow(travelled / MAX_DIST, 2.0)
	if travelled >= MAX_DIST:
		_land()

func _on_body_entered(body: Node) -> void:
	if not flying:
		return
	if body.is_in_group("enemies"):
		body.take_damage(DAMAGE, dir)
	_land()

func _land() -> void:
	flying = false
	set_deferred("monitoring", false)
	sprite.position = Vector2(0, -4)
	sprite.rotation = PI / 2 if dir.x >= 0 else -PI / 2
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)
