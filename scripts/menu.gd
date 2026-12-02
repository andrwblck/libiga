extends Control
## Головне меню: Грати / Продовжити, Нова гра, Музика, Звук, Як грати, Вийти (на ПК).

var BG: Texture2D = load("res://assets/title_bg.png")

var main_box := VBoxContainer.new()
var help_panel := PanelContainer.new()
var help_first: Button  # перша кнопка в довідці (фокус для клавіатури)
var sound_btn: Button
var music_btn: Button
var new_btn: Button
var confirm_new := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var grand := Label.new()
	grand.text = "GRAND"
	grand.position = Vector2(24, 6)
	_style(grand, 18, Color("f0ece0"), 6)
	add_child(grand)
	var title := Label.new()
	title.text = "THASTAVNA"
	title.position = Vector2(22, 22)
	_style(title, 34, Color("fbe14a"), 8)
	add_child(title)
	var sub := Label.new()
	sub.text = "піксельна RPG"
	sub.position = Vector2(26, 64)
	_style(sub, 12, Color("f0ece0"), 4)
	add_child(sub)

	main_box.position = Vector2(26, 90)
	main_box.add_theme_constant_override("separation", 4)
	add_child(main_box)
	var first: Button
	if Game.has_save():
		var d := Game.load_save()
		first = _button("Продовжити (День %d)" % int(d.get("day", 1)), _on_continue)
		new_btn = _button("Нова гра", _on_play)
	else:
		first = _button("Грати", _on_play)
	music_btn = _button("", _on_music)
	sound_btn = _button("", _on_sound)
	_button("Як грати", func(): _show_help(true))
	if not OS.has_feature("web"):
		_button("Вийти", func(): get_tree().quit())
	_update_sound_text()
	first.grab_focus()

	# вікно з керуванням (компактне: має влазити у 270 px висоти разом з кнопкою «Назад»)
	help_panel.add_theme_stylebox_override("panel", panel_style())
	help_panel.custom_minimum_size = Vector2(360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var head := Label.new()
	head.text = "КЕРУВАННЯ"
	_style(head, 12, Color("fbe14a"), 3)
	v.add_child(head)
	var txt := Label.new()
	txt.text = "ПК: WASD — рух · Пробіл — кинути банку\n" \
		+ "     E — дія · Q — насіння · Esc — пауза\n" \
		+ "Телефон: ліва половина — джойстик,\n" \
		+ "     праворуч кнопки КИНУТИ, E, Q"
	_style(txt, 11, Color.WHITE, 3)
	v.add_child(txt)
	var txt2 := Label.new()
	txt2.text = "E робить усе поруч: говорити, рибалити,\n" \
		+ "город, хата (стрім, магазин, шафа, сон), пікап."
	_style(txt2, 11, Color.WHITE, 3)
	v.add_child(txt2)
	var txt3 := Label.new()
	txt3.text = "Інструкції до міні-ігор:"
	_style(txt3, 11, Color("c8c0d0"), 3)
	v.add_child(txt3)
	var tut := HBoxContainer.new()
	tut.add_theme_constant_override("separation", 4)
	for pair in [["Риболовля", "fishing"], ["Город", "farm"], ["Миші", "mice"], ["Стрім", "stream"], ["Дорога", "drive"]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(66, 20)
		_style_button(b)
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(Game.tutorial.open.bind(pair[1]))
		tut.add_child(b)
		if help_first == null:
			help_first = b
	v.add_child(tut)
	var back := Button.new()
	back.text = "Назад"
	_style_button(back)
	back.pressed.connect(func(): _show_help(false))
	v.add_child(back)
	help_panel.add_child(v)
	help_panel.hide()
	add_child(help_panel)

	Game.play_music()

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 22)
	_style_button(b)
	b.pressed.connect(cb)
	main_box.add_child(b)
	return b

func _on_continue() -> void:
	Game.sfx("click")
	Game.continue_game()

func _on_play() -> void:
	Game.sfx("click")
	if Game.has_save() and not confirm_new:
		confirm_new = true  # перше натискання — попередження
		new_btn.text = "Точно? Прогрес зітреться"
		return
	Game.new_game()
	Game.change_scene("res://scenes/main.tscn")

func _on_sound() -> void:
	Game.set_sound(not Game.sound_on)
	Game.sfx("click")
	_update_sound_text()

func _on_music() -> void:
	Game.set_music(not Game.music_on)
	Game.sfx("click")
	_update_sound_text()

func _update_sound_text() -> void:
	music_btn.text = "Музика: увімк" if Game.music_on else "Музика: вимк"
	sound_btn.text = "Звук: увімк" if Game.sound_on else "Звук: вимк"

func _show_help(on: bool) -> void:
	Game.sfx("click")
	help_panel.visible = on
	main_box.visible = not on
	if not on:
		main_box.get_child(0).grab_focus()
	else:
		help_panel.reset_size()  # по центру екрана — щоб «Назад» завжди було видно
		help_panel.position = ((get_viewport_rect().size - help_panel.get_combined_minimum_size()) / 2.0).round()
		help_first.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if help_panel.visible and not Game.tutorial.is_open() and event.is_action_pressed("ui_cancel"):
		_show_help(false)
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- піксельний стиль
static func panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.08, 0.13, 0.92)
	s.border_color = Color("f0ece0")
	s.set_border_width_all(2)
	s.set_content_margin_all(10)
	return s

static func _style(l: Label, size: int, col: Color, outline: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("18141c"))
	l.add_theme_constant_override("outline_size", outline)

static func _style_button(b: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.10, 0.16, 0.9)
	normal.border_color = Color("8a7f9a")
	normal.set_border_width_all(2)
	normal.set_content_margin_all(4)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.22, 0.18, 0.30, 0.95)
	hover.border_color = Color("fbe14a")
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.32, 0.26, 0.12, 0.95)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color("f0ece0"))
	b.add_theme_color_override("font_hover_color", Color("fbe14a"))
	b.add_theme_color_override("font_focus_color", Color("fbe14a"))
