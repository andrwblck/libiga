extends Control
## Міні-гра «виважування»: тримай E (або кнопку E на телефоні), щоб зелена зона йшла вгору,
## відпусти — падає. Поки риба в зоні, шкала улову росте. Повна шкала — риба твоя, порожня — зірвалась.

signal finished(success: bool)

const TRACK_H := 170.0   # висота «води» в пікселях
const TRACK_X := 18.0
const TRACK_W := 22.0
const TOP := 18.0
const FISH_H := 10.0
const FISH_TEX := preload("res://assets/fish.png")

var difficulty := 0.3
var zone_h := 44.0
var zone_y := 0.0        # верх зони, від верху «води»
var zone_v := 0.0
var fish_y := 0.0        # верх риби
var fish_target := 0.0
var fish_timer := 0.0
var fish_speed := 60.0
var progress := 0.3      # 0..1
var done := false
var holding := false
var reel_tick := 0.0
var t := 0.0
var icon := AtlasTexture.new()

func setup(diff: float, icon_frame: int) -> void:
	difficulty = clampf(diff, 0.0, 1.0)
	zone_h = lerpf(48.0, 26.0, difficulty)
	icon.atlas = FISH_TEX
	icon.region = Rect2(icon_frame * 32, 0, 32, 16)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("minigame")  # поки вона на екрані, підказки виводяться зверху
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(62, TRACK_H + 46)
	# по центру екрана — щоб не перекривати кнопки керування праворуч
	var vs := get_viewport_rect().size
	position = Vector2((vs.x - size.x) / 2.0, (vs.y - size.y) / 2.0)
	zone_y = TRACK_H - zone_h
	fish_y = TRACK_H * 0.5
	fish_target = fish_y
	Game.sfx("bite")

func _process(delta: float) -> void:
	if done:
		return
	t += delta
	holding = Input.is_action_pressed("interact") or Input.is_action_pressed("attack")
	# зона: тримаєш — вгору, відпустив — вниз (з інерцією)
	zone_v += (-720.0 if holding else 560.0) * delta
	zone_v = clampf(zone_v, -260.0, 300.0)
	zone_y += zone_v * delta
	if zone_y < 0.0:
		zone_y = 0.0
		zone_v = 0.0
	elif zone_y > TRACK_H - zone_h:
		zone_y = TRACK_H - zone_h
		zone_v = -zone_v * 0.25  # трохи відскакує від дна

	# риба: обирає нову ціль; важкі риби — частіше і різкіше (ривки)
	fish_timer -= delta
	if fish_timer <= 0.0:
		fish_timer = lerpf(1.5, 0.45, difficulty) * randf_range(0.6, 1.3)
		fish_target = randf_range(0.0, TRACK_H - FISH_H)
		fish_speed = lerpf(35.0, 150.0, difficulty)
		if randf() < difficulty * 0.55:
			fish_speed *= 2.2  # ривок
	fish_y = move_toward(fish_y, fish_target, fish_speed * delta)
	fish_y = clampf(fish_y + sin(t * (6.0 + difficulty * 10.0)) * difficulty * 0.8, 0.0, TRACK_H - FISH_H)

	var center := fish_y + FISH_H / 2.0
	var inside := center >= zone_y and center <= zone_y + zone_h
	if inside:
		progress += 0.30 * delta
		reel_tick -= delta
		if reel_tick <= 0.0:
			reel_tick = 0.16
			Game.sfx("reel")
	else:
		progress -= lerpf(0.16, 0.30, difficulty) * delta
	if progress >= 1.0:
		_finish(true)
	elif progress <= 0.0:
		_finish(false)
	queue_redraw()

func fish_inside() -> bool:
	var center := fish_y + FISH_H / 2.0
	return center >= zone_y and center <= zone_y + zone_h

func _finish(success: bool) -> void:
	done = true
	progress = clampf(progress, 0.0, 1.0)
	queue_redraw()
	finished.emit(success)
	queue_free()

func _draw() -> void:
	var font := get_theme_default_font()
	# рамка
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.09, 0.08, 0.13, 0.92))
	draw_rect(Rect2(0, 0, size.x, size.y), Color("f0ece0"), false, 2.0)
	draw_string(font, Vector2(6, 13), "Тримай E", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fbe14a"))
	# вода з градієнтом
	for i in 10:
		var c := Color("3c7aa0").lerp(Color("1e4060"), i / 9.0)
		draw_rect(Rect2(TRACK_X, TOP + TRACK_H * i / 10.0, TRACK_W, TRACK_H / 10.0 + 1), c)
	# зона гравця
	var zc := Color(0.45, 0.95, 0.45, 0.5) if fish_inside() else Color(0.45, 0.95, 0.45, 0.28)
	draw_rect(Rect2(TRACK_X - 2, TOP + zone_y, TRACK_W + 4, zone_h), zc)
	draw_rect(Rect2(TRACK_X - 2, TOP + zone_y, TRACK_W + 4, zone_h), Color("aaff9a"), false, 1.0)
	# риба (силует, поки не спіймав)
	var fr := Rect2(TRACK_X - 1, TOP + fish_y - 3, 24, 12)
	draw_texture_rect(icon, fr, false, Color(0.08, 0.1, 0.16))
	# шкала улову
	var px := TRACK_X + TRACK_W + 6
	draw_rect(Rect2(px, TOP, 8, TRACK_H), Color(0.15, 0.13, 0.2))
	var h := TRACK_H * progress
	draw_rect(Rect2(px, TOP + TRACK_H - h, 8, h), Color("e0503c").lerp(Color("7ee05a"), progress))
	draw_rect(Rect2(px, TOP, 8, TRACK_H), Color("f0ece0"), false, 1.0)
	draw_string(font, Vector2(5, TOP + TRACK_H + 14), "відпусти —", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("c8c0d0"))
	draw_string(font, Vector2(5, TOP + TRACK_H + 24), "зона вниз", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("c8c0d0"))
