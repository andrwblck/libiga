extends Control
## Сенсорне керування для телефонів: джойстик (ліва половина екрана) і кнопки праворуч.
## На ПК без сенсорного екрана — сховано.

const JOY_HOME := Vector2(66, 204)
const JOY_RADIUS := 33.0
const ATTACK_POS := Vector2(435, 216)
const TALK_POS := Vector2(393, 174)
const FULL_POS := Vector2(459, 18)
const PAUSE_POS := Vector2(429, 18)
const SEED_POS := Vector2(352, 230)
const BTN_RADIUS := 21.0

var joy_touch := -1
var joy_center := JOY_HOME
var joy_knob := JOY_HOME
var pressed := {}  # індекс дотику -> назва дії

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		visible = true  # з'явиться при першому дотику, навіть якщо не визначилось одразу
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and event.index == joy_touch:
		_move_knob(event.position)

func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if e.position.distance_to(FULL_POS) < 16:
			_toggle_fullscreen()
		elif e.position.distance_to(SEED_POS) < 16:
			_send_action("next_seed", true)
			_send_action("next_seed", false)
		elif e.position.distance_to(PAUSE_POS) < 14:
			_send_action("pause", true)
			_send_action("pause", false)
		elif e.position.distance_to(ATTACK_POS) < BTN_RADIUS + 4:
			_press(e.index, "attack")
		elif e.position.distance_to(TALK_POS) < BTN_RADIUS + 4:
			_press(e.index, "interact")
		elif e.position.x < 240 and joy_touch == -1:
			joy_touch = e.index
			joy_center = e.position
			_move_knob(e.position)
	else:
		if e.index == joy_touch:
			joy_touch = -1
			joy_center = JOY_HOME
			_move_knob(JOY_HOME)
		elif pressed.has(e.index):
			_send_action(pressed[e.index], false)
			pressed.erase(e.index)
			queue_redraw()

func _press(index: int, action: String) -> void:
	pressed[index] = action
	_send_action(action, true)
	queue_redraw()

func _send_action(action: String, is_pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = is_pressed
	Input.parse_input_event(ev)

func _move_knob(pos: Vector2) -> void:
	var offset := (pos - joy_center).limit_length(JOY_RADIUS)
	joy_knob = joy_center + offset
	var v := offset / JOY_RADIUS
	_set_axis("move_left", "move_right", v.x)
	_set_axis("move_up", "move_down", v.y)
	queue_redraw()

func _set_axis(neg: String, pos: String, value: float) -> void:
	if absf(value) < 0.2:
		value = 0.0
	if value < 0:
		Input.action_press(neg, -value)
	else:
		Input.action_release(neg)
	if value > 0:
		Input.action_press(pos, value)
	else:
		Input.action_release(pos)

func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _draw() -> void:
	var dim := Color(1, 1, 1, 0.18)
	var bright := Color(1, 1, 1, 0.45)
	draw_circle(joy_center, JOY_RADIUS, dim)
	draw_circle(joy_knob, 13, bright)
	var held: Array = pressed.values()
	draw_circle(ATTACK_POS, BTN_RADIUS, bright if "attack" in held else dim)
	draw_circle(TALK_POS, BTN_RADIUS - 3, bright if "interact" in held else dim)
	var font := get_theme_default_font()
	draw_string(font, ATTACK_POS + Vector2(-15, 4), "КИНУТИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	draw_string(font, TALK_POS + Vector2(-4, 4), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	# кнопка повноекранного режиму
	draw_rect(Rect2(FULL_POS - Vector2(9, 7), Vector2(18, 14)), bright, false, 1.0)
	draw_circle(SEED_POS, 13, dim)  # перемкнути насіння
	draw_string(font, SEED_POS + Vector2(-4, 4), "Q", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	draw_rect(Rect2(PAUSE_POS + Vector2(-5, -7), Vector2(3, 14)), bright)  # кнопка паузи
	draw_rect(Rect2(PAUSE_POS + Vector2(2, -7), Vector2(3, 14)), bright)
