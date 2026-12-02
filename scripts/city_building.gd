extends Node2D
## Будівля міста (з OpenStreetMap, див. tools/gen_city.py): піксельне псевдо-3D.
## Стіни, що дивляться на камеру (на південь) — з вікнами по поверхах і дверима;
## засніжений дах з кольоровим звисом, гребенем і схилами; комин; у церкви — баня з хрестом.
## Колізія — контур на землі (окреме StaticBody2D у неsортованому шарі).
## Y-сортування з героєм: поки герой поруч, точка вузла по Y = передня (нижня) лінія контуру саме
## під героєм — тоді біля кутів повернутих будинків герой не «пірнає» за стіну. Малюнок при цьому
## лишається на місці (зсув компенсуємо в _draw).
## Та сама логіка — у tools/preview_city.py.

const INK := Color8(34, 30, 40)
const SNOW_ROOF := Color8(238, 242, 248)
const SNOW_ROOF_SH := Color8(214, 222, 236)
const GOLD := Color8(212, 172, 64)
const RISE := {"house": 10, "public": 12, "school": 12, "church": 16, "shed": 4}

var pts := PackedVector2Array()   # контур відносно точки вузла
var h := 30.0
var kind := "house"
var wall := Color.WHITE
var roof := Color.WHITE
var ridge := PackedVector2Array()  # гребінь (2 точки) або порожньо
var polys: Array = []              # [PackedVector2Array, Color] — готові до малювання
var lines: Array = []              # [PackedVector2Array, Color, ширина]
var base := Vector2.ZERO           # точка, відносно якої задано контур (низ контуру)
var minx := 0.0
var maxx := 0.0
var body: StaticBody2D
var hero: Node2D

## b — запис з city.json; solids — куди класти колізію (не Y-сортований вузол)
func setup(b: Dictionary, solids: Node = null) -> void:
	var p: Array = b["p"]
	var maxy := -INF
	var sx := 0.0
	for i in range(0, p.size(), 2):
		maxy = maxf(maxy, p[i + 1])
		sx += p[i]
	position = Vector2(roundf(sx / (p.size() / 2)), maxy)
	base = position
	for i in range(0, p.size(), 2):
		pts.append(Vector2(p[i], p[i + 1]) - position)
	minx = INF
	maxx = -INF
	for q in pts:
		minx = minf(minx, q.x)
		maxx = maxf(maxx, q.x)
	h = float(b["h"])
	kind = b["k"]
	wall = Color8(int(b["w"][0]), int(b["w"][1]), int(b["w"][2]))   # числа з JSON — дробові
	roof = Color8(int(b["r"][0]), int(b["r"][1]), int(b["r"][2]))
	if b["rg"] != null:
		var rg: Array = b["rg"]
		ridge = PackedVector2Array([Vector2(rg[0], rg[1]) - position, Vector2(rg[2], rg[3]) - position])
	body = StaticBody2D.new()
	body.position = position
	_collision()
	if solids:
		solids.add_child(body)
	else:
		add_child(body)
		body.position = Vector2.ZERO
	_build()

func _exit_tree() -> void:
	if is_instance_valid(body) and body.get_parent() != self:
		body.queue_free()

## Передня (нижня) лінія контуру над точкою x (відносно base)
func front_y(x: float) -> float:
	x = clampf(x, minx + 0.5, maxx - 0.5)
	var best := -INF
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var c := pts[(i + 1) % n]
		if (a.x - x) * (c.x - x) <= 0.0 and absf(c.x - a.x) > 0.001:
			best = maxf(best, a.y + (c.y - a.y) * (x - a.x) / (c.x - a.x))
	return best if best > -INF else 0.0

func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group("player")
		if hero == null:
			return
	var rel := hero.global_position - base
	var key := 0.0
	if rel.x > minx - 30.0 and rel.x < maxx + 30.0 and rel.y > -h - 200.0 and rel.y < 40.0:
		key = front_y(rel.x)
	var y := base.y + key
	if y != position.y:
		position.y = y
		queue_redraw()

func _collision() -> void:
	var parts := Geometry2D.decompose_polygon_in_convex(pts)
	if parts.is_empty():
		parts = [Geometry2D.convex_hull(pts)]
	for part in parts:
		var cs := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = part
		cs.shape = shape
		body.add_child(cs)

static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1))

static func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])

func _poly(p: PackedVector2Array, c: Color) -> void:
	if Geometry2D.triangulate_polygon(p).is_empty():
		p = Geometry2D.convex_hull(p)       # кривий контур з карти — малюємо опуклу оболонку
		if p.size() < 4:
			return
	polys.append([p, c])

func _build() -> void:
	var up := Vector2(0, -h)
	var n := pts.size()
	# стіни, що дивляться на камеру
	var walls: Array = []
	for i in n:
		var a := pts[i]
		var c := pts[(i + 1) % n]
		var e := c - a
		var ln := e.length()
		if ln < 1.0:
			continue
		var nrm := Vector2(e.y, -e.x) / ln
		if Geometry2D.is_point_in_polygon((a + c) / 2.0 + nrm * 1.5, pts):
			nrm = -nrm
		if nrm.y > 0.05:
			walls.append([a, c, nrm, ln])
	walls.sort_custom(func(w1, w2): return minf(w1[0].y, w1[1].y) < minf(w2[0].y, w2[1].y))
	var floors := maxi(1, int(h / 30.0))
	var fh := h / floors
	for w in walls:
		var a: Vector2 = w[0]
		var c: Vector2 = w[1]
		var nrm: Vector2 = w[2]
		var ln: float = w[3]
		var k := 0.78 + 0.22 * nrm.y - 0.06 * nrm.x
		_poly(PackedVector2Array([a, c, c + up, a + up]), _shade(wall, k))
		_poly(PackedVector2Array([a, c, c + Vector2(0, -4), a + Vector2(0, -4)]), _shade(wall, k * 0.72))  # цоколь
		var nwin := 0 if kind == "shed" else int(ln / 22.0)
		for f in floors:
			for j in nwin:
				var u := (j + 0.5) / nwin
				var x := a.x + (c.x - a.x) * u
				var y0 := a.y + (c.y - a.y) * u - f * fh - fh * 0.42
				polys.append([_rect(x - 4, y0 - 8, x + 4, y0 + 3), Color8(82, 70, 62)])
				polys.append([_rect(x - 3, y0 - 7, x + 3, y0 + 2), Color8(170, 204, 228)])
				polys.append([_rect(x - 3, y0 - 7, x - 1, y0 + 2), Color8(214, 232, 244)])
				polys.append([_rect(x - 5, y0 + 3, x + 5, y0 + 4), SNOW_ROOF])
	# двері посередині найдовшої видимої стіни
	if not walls.is_empty() and kind in ["house", "public", "school", "church", "apartments"]:
		var best = walls[0]
		for w in walls:
			if w[3] > best[3]:
				best = w
		if best[3] > 26.0:
			var a: Vector2 = best[0]
			var c: Vector2 = best[1]
			var bl: float = best[3]
			var x: float = (a.x + c.x) / 2.0 + 9.0
			var y: float = (a.y + c.y) / 2.0 + (c.y - a.y) * 9.0 / bl
			polys.append([_rect(x - 5, y - 17, x + 5, y), Color8(96, 62, 40)])
			polys.append([_rect(x - 4, y - 16, x + 4, y), Color8(128, 86, 56)])
	# дах
	var rp := PackedVector2Array()
	for p in pts:
		rp.append(p + up)
	_poly(rp, roof)
	var cen := Vector2.ZERO
	for p in rp:
		cen += p
	cen /= rp.size()
	var inset := PackedVector2Array()
	for p in rp:
		inset.append(Vector2(p.x + (cen.x - p.x) * 0.12 if absf(cen.x - p.x) > 6 else p.x,
			p.y + (cen.y - p.y) * 0.12 if absf(cen.y - p.y) > 6 else p.y))
	_poly(inset, SNOW_ROOF)
	var rise: float = RISE.get(kind, 0)
	if ridge.size() == 2:
		var r0 := ridge[0] + up + Vector2(0, -rise)
		var r1 := ridge[1] + up + Vector2(0, -rise)
		for p in rp:   # схили від кутів до гребеня
			var e := r0 if p.distance_squared_to(r0) < p.distance_squared_to(r1) else r1
			lines.append([PackedVector2Array([p, e]), roof, 1.0])
		lines.append([PackedVector2Array([r0, r1]), _shade(roof, 0.8), 2.0])
		if kind == "house":
			var ch := (r0 + r1) / 2.0 + Vector2(6, 2)
			polys.append([_rect(ch.x - 3, ch.y - 12, ch.x + 3, ch.y), Color8(150, 84, 70)])
			polys.append([_rect(ch.x - 4, ch.y - 14, ch.x + 4, ch.y - 11), SNOW_ROOF])
		if kind == "church":
			var d := (r0 + r1) / 2.0
			polys.append([_rect(d.x - 7, d.y - 16, d.x + 7, d.y), _shade(wall, 0.95)])
			polys.append([PackedVector2Array([Vector2(d.x - 9, d.y - 16), Vector2(d.x, d.y - 30), Vector2(d.x + 9, d.y - 16)]), GOLD])
			lines.append([PackedVector2Array([Vector2(d.x, d.y - 30), Vector2(d.x, d.y - 40)]), GOLD, 2.0])
			lines.append([PackedVector2Array([Vector2(d.x - 4, d.y - 36), Vector2(d.x + 4, d.y - 36)]), GOLD, 2.0])
	else:
		var par := PackedVector2Array()   # плаский дах з парапетом
		for p in rp:
			par.append(p + (cen - p) * 0.3)
		_poly(par, SNOW_ROOF_SH)
	var outline := rp.duplicate()
	outline.append(rp[0])
	lines.append([outline, INK, 1.0])
	for w in walls:
		var a: Vector2 = w[0]
		var c: Vector2 = w[1]
		lines.append([PackedVector2Array([a, c]), INK, 1.0])
		lines.append([PackedVector2Array([a, a + up]), INK, 1.0])
		lines.append([PackedVector2Array([c, c + up]), INK, 1.0])

func _draw() -> void:
	draw_set_transform(Vector2(0, base.y - position.y))   # малюнок на місці, хоч точка сортування зсунулась
	for p in polys:
		draw_colored_polygon(p[0], p[1])
	for l in lines:
		draw_polyline(l[0], l[1], l[2])
