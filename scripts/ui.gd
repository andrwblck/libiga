extends CanvasLayer
## Інтерфейс: серця HP, золото, вікно діалогу.

var heart_tex: Texture2D = load("res://assets/heart.png")
var hearts := HBoxContainer.new()
var gold_label := Label.new()
var dialogue_panel := PanelContainer.new()
var dialogue_label := Label.new()
var lines: PackedStringArray = []
var line_index := 0
var speaker := ""

func _ready() -> void:
	hearts.position = Vector2(4, 4)
	hearts.add_theme_constant_override("separation", 0)
	add_child(hearts)

	gold_label.position = Vector2(4, 14)
	gold_label.add_theme_font_size_override("font_size", 10)
	gold_label.add_theme_color_override("font_color", Color("fbf236"))
	gold_label.text = "Золото: 0"
	add_child(gold_label)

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

	Game.hp_changed.connect(_on_hp_changed)
	Game.gold_changed.connect(_on_gold_changed)
	Game.dialogue_started.connect(_on_dialogue_started)

func _on_gold_changed(v: int) -> void:
	gold_label.text = "Золото: %d" % v

func _on_hp_changed(hp: int, max_hp: int) -> void:
	for c in hearts.get_children():
		c.queue_free()
	for i in max_hp:
		var at := AtlasTexture.new()
		at.atlas = heart_tex
		at.region = Rect2(0 if i < hp else 8, 0, 8, 8)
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
	dialogue_label.text = "%s: %s\n[E / БИТИ — далі]" % [speaker, lines[line_index]]

func _unhandled_input(event: InputEvent) -> void:
	if not dialogue_panel.visible:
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
