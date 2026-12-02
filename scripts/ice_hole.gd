extends Node2D
## Ополонка на замерзлій водоймі міста (точки — з tools/gen_city.py). Лід можна обходити,
## а рибалити — стоячи біля ополонки. Той самий інтерфейс, що мав ставок: can_fish_from / cast_point.

const R := Vector2(15, 9)       # піврадіуси ополонки
const REACH := 64.0              # звідки можна закинути

func _ready() -> void:
	add_to_group("water")
	z_index = -1

func _draw() -> void:
	# сніговий вал навколо, темна вода, відблиск
	_ellipse(Vector2(0, 1), R + Vector2(5, 4), Color8(236, 242, 250))
	_ellipse(Vector2(0, 2), R + Vector2(2, 2), Color8(150, 176, 204))
	_ellipse(Vector2.ZERO, R, Color8(36, 70, 104))
	_ellipse(Vector2(-4, -2), Vector2(6, 2), Color8(70, 112, 150))
	for a in [-2.6, -0.4, 1.2]:
		draw_rect(Rect2(Vector2(cos(a) * (R.x + 4), sin(a) * (R.y + 3)) - Vector2(2, 1), Vector2(4, 2)), Color8(250, 252, 255))

func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 20:
		var t := TAU * i / 20.0
		p.append(c + Vector2(cos(t) * r.x, sin(t) * r.y).round())
	draw_colored_polygon(p, col)

## 0 — середина ополонки, 1 — її край
func water_distance(world_pos: Vector2) -> float:
	return ((world_pos - global_position) / R).length()

func can_fish_from(world_pos: Vector2) -> bool:
	return world_pos.distance_to(global_position) < REACH

## Поплавок — у ополонку
func cast_point(_world_pos: Vector2) -> Vector2:
	return global_position + Vector2(randf_range(-4, 4), randf_range(-2, 2))
