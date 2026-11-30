extends CanvasLayer
## Інтерфейс: серця HP, золото, улов, спливаючі повідомлення, вікно діалогу.

var heart_tex: Texture2D = load("res://assets/heart.png")
var hearts := HBoxContainer.new()
var gold_label := Label.new()
var fish_label := Label.new()
var toast_label := Label.new()
var toast_tween: Tween
var pause_panel := PanelContainer.new()
var pause_sound: Button
const Menu := preload("res://scripts/menu.gd")
var dialogue_panel := PanelContainer.new()
var dialogue_label := Label.new()
var lines: PackedStringArray = []
var line_index := 0
var speaker := ""

func _ready() -> void:
	add_to_group("ui")
	hearts.position = Vector2(4, 4)
	hearts.add_theme_constant_override("separation", 0)
	add_child(hearts)

	gold_label.position = Vector2(4, 16)
	gold_label.text = "Золото: 0"
	_style_label(gold_label, Color("fbe14a"), 11)
	add_child(gold_label)
	fish_label.position = Vector2(4, 31)
	fish_label.text = "Улов: 0"
	_style_label(fish_label, Color("a8dcf0"), 11)
	add_child(fish_label)

	toast_label.position = Vector2(40, 40)
	toast_label.size = Vector2(400, 20)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(toast_label, Color.WHITE, 12)
	toast_label.modulate.a = 0.0
	add_child(toast_label)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.12, 0.2, 0.92)
	style.border_color = Color("cbdbfc")
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	dialogue_panel.add_theme_stylebox_override("panel", style)
	dialogue_panel.position = Vector2(105, 190)
	dialogue_panel.size = Vector2(270, 72)
	dialogue_label.add_theme_font_size_override("font_size", 11)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size = Vector2(262, 64)
	dialogue_panel.add_child(dialogue_label)
	dialogue_panel.hide()
	add_child(dialogue_panel)

	add_child(preload("res://scripts/touch_controls.gd").new())

	# пауза (працює, коли гра на паузі)
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_theme_stylebox_override("panel", Menu.panel_style())
	pause_panel.position = Vector2(160, 70)
	pause_panel.custom_minimum_size = Vector2(160, 0)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	var pt := Label.new()
	pt.text = "ПАУЗА"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Menu._style(pt, 16, Color("fbe14a"), 4)
	pv.add_child(pt)
	_pause_button(pv, "Продовжити", toggle_pause)
	pause_sound = _pause_button(pv, "", _on_pause_sound)
	_pause_button(pv, "Головне меню", Game.go_to_menu)
	pause_panel.add_child(pv)
	pause_panel.hide()
	add_child(pause_panel)
	_update_pause_sound()

	Game.hp_changed.connect(_on_hp_changed)
	Game.gold_changed.connect(_on_gold_changed)
	Game.fish_changed.connect(_on_fish_changed)
	Game.toast.connect(_on_toast)
	Game.dialogue_started.connect(_on_dialogue_started)

func _pause_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 24)
	Menu._style_button(b)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	pause_panel.visible = p
	Game.sfx("click")
	if p:
		pause_panel.get_child(0).get_child(1).grab_focus()

func _on_pause_sound() -> void:
	Game.set_sound(not Game.sound_on)
	Game.sfx("click")
	_update_pause_sound()

func _update_pause_sound() -> void:
	pause_sound.text = "Звук: увімк" if Game.sound_on else "Звук: вимк"

func _style_label(l: Label, col: Color, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("18141c"))
	l.add_theme_constant_override("outline_size", 3)

func _on_fish_changed(count: int, value: int) -> void:
	fish_label.text = "Улов: %d (на %d золота)" % [count, value] if count > 0 else "Улов: 0"

func _on_toast(text: String) -> void:
	toast_label.text = text
	if toast_tween:
		toast_tween.kill()
	toast_label.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(2.2)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)

func _on_gold_changed(v: int) -> void:
	gold_label.text = "Золото: %d" % v

func _on_hp_changed(hp: int, max_hp: int) -> void:
	for c in hearts.get_children():
		c.queue_free()
	for i in max_hp:
		var at := AtlasTexture.new()
		at.atlas = heart_tex
		at.region = Rect2(0 if i < hp else 12, 0, 12, 11)
		var r := TextureRect.new()
		r.texture = at
		hearts.add_child(r)

func _on_dialogue_started(who: String, new_lines: PackedStringArray) -> void:
	speaker = who
	lines = new_lines
	line_index = 0
	_show_line()
	dialogue_panel.show()

func _show_line() -> void:
	Game.sfx("talk")
	dialogue_label.text = "%s: %s\n[E — далі]" % [speaker, lines[line_index]]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		toggle_pause()
		return
	if get_tree().paused or not dialogue_panel.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		get_viewport().set_input_as_handled()
		line_index += 1
		if line_index >= lines.size():
			dialogue_panel.hide()
			# відкладено, щоб те саме натискання не відкрило діалог знову
			Game.call_deferred("end_dialogue")
		else:
			_show_line()
