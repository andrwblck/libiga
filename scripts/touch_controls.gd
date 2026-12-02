extends Control
## Сенсорне керування для телефонів: джойстик (ліва половина екрана; до упору — біг) і кнопки праворуч.
## На ПК без сенсорного екрана — сховано.

# позиції рахуються від країв екрана (_layout), бо екран буває ширший за 16:9
const EDGE_X := 18.0  # відступ від бокових країв — під «чубчик» iPhone
var JOY_HOME := Vector2(66, 204)
const JOY_RADIUS := 33.0
var ATTACK_POS := Vector2(435, 216)
var TALK_POS := Vector2(393, 174)
var FULL_POS := Vector2(459, 18)
var PAUSE_POS := Vector2(429, 18)
const BTN_RADIUS := 21.0

var joy_touch := -1
var joy_center := JOY_HOME
var joy_knob := JOY_HOME
var pressed := {}  # індекс дотику -> назва дії
var sprinting := false  # джойстик до упору — «тримаємо Shift»
var hidden_by_modal := false  # меню/магазин/пауза/інструкція — кнопки ховаються і не заважають

func _layout() -> void:
	var s := get_viewport_rect().size
	JOY_HOME = Vector2(66 + EDGE_X, s.y - 66)
	ATTACK_POS = Vector2(s.x - 45 - EDGE_X, s.y - 54)
	TALK_POS = Vector2(s.x - 87 - EDGE_X, s.y - 96)
	FULL_POS = Vector2(s.x - 21 - EDGE_X, 18)
	PAUSE_POS = Vector2(s.x - 51 - EDGE_X, 18)
	if joy_touch == -1:
		joy_center = JOY_HOME
		joy_knob = JOY_HOME
	queue_redraw()

func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()

func _process(_delta: float) -> void:
	var ui = get_parent()
	var modal: bool = ui.modal_open() if ui and ui.has_method("modal_open") else false
	if modal != hidden_by_modal:
		hidden_by_modal = modal
		if modal:
			release_all()
		queue_redraw()

## Відпустити все: дії, джойстик (щоб нічого не «залипло»)
func release_all() -> void:
	for idx in pressed:
		_send_action(pressed[idx], false)
	pressed.clear()
	joy_touch = -1
	joy_center = JOY_HOME
	_move_knob(JOY_HOME)

func _exit_tree() -> void:
	release_all()  # перехід у поїздку/меню — нічого не лишається натиснутим

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		visible = true  # з'явиться при першому дотику, навіть якщо не визначилось одразу
	if hidden_by_modal:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and event.index == joy_touch:
		_move_knob(event.position)

func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if e.position.distance_to(FULL_POS) < 16:
			_toggle_fullscreen()
		elif e.position.distance_to(PAUSE_POS) < 14:
			_send_action("pause", true)
			_send_action("pause", false)
		elif e.position.distance_to(ATTACK_POS) < BTN_RADIUS + 4:
			_press(e.index, "attack")
		elif e.position.distance_to(TALK_POS) < BTN_RADIUS + 4:
			_press(e.index, "interact")
		elif e.position.x < get_viewport_rect().size.x / 2 and joy_touch == -1:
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
	var full := offset.length() >= JOY_RADIUS * 0.95
	if full != sprinting:
		sprinting = full
		_send_action("sprint", full)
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
	if OS.has_feature("web_ios"):
		# Safari на iPhone не дає сайтам повний екран — тільки як застосунок з початкового екрана
		Game.show_toast("iPhone: Поділитися → «На початковий екран» — і гра буде на весь екран")
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

# кольори кнопок: темна напівпрозора основа + світла обвідка + темний контур —
# видно і на снігу, і на траві, і вночі
const FILL := Color(0.08, 0.07, 0.12, 0.45)
const FILL_ON := Color(0.98, 0.88, 0.29, 0.6)
const RING := Color(1, 1, 1, 0.85)
const EDGE := Color(0.06, 0.05, 0.09, 0.9)

func _button(pos: Vector2, r: float, on: bool) -> void:
	draw_circle(pos, r + 1.5, EDGE)
	draw_circle(pos, r, FILL_ON if on else FILL)
	draw_arc(pos, r - 0.5, 0, TAU, 40, RING, 1.5)

func _label(font: Font, pos: Vector2, text: String, size: int) -> void:
	# текст з темним контуром
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, EDGE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)

func _draw() -> void:
	if hidden_by_modal:
		return
	var held: Array = pressed.values()
	var font := get_theme_default_font()
	# джойстик
	draw_circle(joy_center, JOY_RADIUS + 1.5, EDGE)
	draw_circle(joy_center, JOY_RADIUS, FILL)
	draw_arc(joy_center, JOY_RADIUS - 0.5, 0, TAU, 48, RING, 1.5)
	_button(joy_knob, 13, joy_touch != -1)
	if sprinting:
		draw_arc(joy_center, JOY_RADIUS + 3.0, 0, TAU, 48, Color("fbe14a"), 2.0)
		_label(font, joy_center + Vector2(-9, -JOY_RADIUS - 8), "БІГ", 9)
	# кнопки дій
	_button(ATTACK_POS, BTN_RADIUS, "attack" in held)
	_label(font, ATTACK_POS + Vector2(-17, 4), "КИНУТИ", 9)
	_button(TALK_POS, BTN_RADIUS - 3, "interact" in held)
	_label(font, TALK_POS + Vector2(-4, 5), "E", 13)
	# повний екран і пауза
	_button(FULL_POS, 11, false)
	draw_rect(Rect2(FULL_POS - Vector2(6, 4), Vector2(12, 8)), RING, false, 1.5)
	_button(PAUSE_POS, 11, false)
	draw_rect(Rect2(PAUSE_POS + Vector2(-4, -5), Vector2(3, 10)), RING)
	draw_rect(Rect2(PAUSE_POS + Vector2(1, -5), Vector2(3, 10)), RING)
