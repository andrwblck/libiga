extends Node2D
## Ставок: малюнок, колізія по березі і перевірка «чи можна тут рибалити».
## Форма берега — та сама формула, що й у tools/gen_world.py (pond_r).

const TEX := preload("res://assets/pond.png")
var ax := 0.0  # піврадіуси води
var ay := 0.0

func _ready() -> void:
	add_to_group("water")
	ax = TEX.get_width() / 2.0 - 22
	ay = TEX.get_height() / 2.0 - 22
	var s := Sprite2D.new()
	s.texture = TEX
	add_child(s)
	# колізія трохи всередині лінії води, щоб гравець міг підійти до самого краю
	var body := StaticBody2D.new()
	var poly := CollisionPolygon2D.new()
	var pts := PackedVector2Array()
	for i in 64:
		var th := TAU * i / 64.0
		var r := shore_r(th) * 0.93
		pts.append(Vector2(cos(th) * ax * r, sin(th) * ay * r))
	poly.polygon = pts
	body.add_child(poly)
	add_child(body)

func shore_r(th: float) -> float:
	return 1.0 + 0.07 * sin(3.0 * th + 0.6) + 0.05 * cos(5.0 * th)

## 0 — центр ставка, 1 — лінія води, >1 — берег і далі
func water_distance(world_pos: Vector2) -> float:
	var d := (world_pos - global_position) / Vector2(ax, ay)
	return d.length() / shore_r(atan2(d.y, d.x))

func can_fish_from(world_pos: Vector2) -> bool:
	return water_distance(world_pos) < 1.25

## Куди впаде поплавок: у воду між гравцем і центром ставка
func cast_point(world_pos: Vector2) -> Vector2:
	var d := water_distance(world_pos)
	var k := clampf(0.5 / maxf(d, 0.01), 0.0, 1.0)
	var spot := global_position + (world_pos - global_position) * k
	# не далі ніж 120 px від гравця
	return world_pos + (spot - world_pos).limit_length(120.0)
