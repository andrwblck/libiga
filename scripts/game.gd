extends Node
## Глобальний стан гри (autoload "Game"). Доступний з будь-якого скрипта як Game.gold тощо.

signal gold_changed(value: int)
signal hp_changed(hp: int, max_hp: int)
signal fish_changed(count: int, value: int)
signal toast(text: String)
signal dialogue_started(speaker: String, lines: PackedStringArray)
signal dialogue_finished

## Що можна спіймати: назва, кадр у assets/fish.png, ціна, шанс (вага),
## difficulty — наскільки важко виважити (0 легко … 1 дуже важко)
const CATCH := [
	{"name": "Карась", "frame": 0, "value": 5, "weight": 45, "difficulty": 0.25},
	{"name": "Окунь", "frame": 1, "value": 8, "weight": 28, "difficulty": 0.45},
	{"name": "Щука", "frame": 2, "value": 20, "weight": 12, "difficulty": 0.75},
	{"name": "Сом", "frame": 3, "value": 50, "weight": 4, "difficulty": 0.95},
	{"name": "Старий кросівок", "frame": 4, "value": 0, "weight": 11, "difficulty": 0.1},
]

var gold := 0
var fish_count := 0
var fish_value := 0
var in_dialogue := false
var sound_on := true

const SETTINGS := "user://settings.cfg"
const SFX := ["bark", "bite", "cast", "catch", "click", "coin", "fail", "glass", "hit", "hurt",
	"pickup", "putdown", "quest", "reel", "slime_die", "splash", "talk", "throw"]
const HEAR_DIST := 360.0  # далі цієї відстані від героя звук не чути

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var music := AudioStreamPlayer.new()
# без екрана (автотест на GitHub) звук не граємо — там немає звукової карти
var audio_enabled := DisplayServer.get_name() != "headless"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # звук і меню працюють і на паузі
	_setup_inputs()
	_load_settings()
	for n in SFX:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	music.stream = load("res://assets/sfx/music.wav")
	music.volume_db = -6.0
	music.finished.connect(music.play)  # по колу
	add_child(music)

func _exit_tree() -> void:
	# зупиняємо звук перед виходом, щоб рушій коректно звільнив аудіо
	music.stop()
	for p in _players:
		p.stop()

# ---------------------------------------------------------------- звук
## Програти звук. at — де він лунає у світі (тихіше, якщо далеко від героя).
func sfx(sound: String, at: Vector2 = Vector2.INF) -> void:
	if not audio_enabled or not _streams.has(sound):
		return
	var vol := 0.0
	if at != Vector2.INF:
		var hero = get_tree().get_first_node_in_group("player")
		if hero:
			var d: float = hero.global_position.distance_to(at)
			if d > HEAR_DIST:
				return
			vol = linear_to_db(1.0 - d / HEAR_DIST * 0.85)
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sound]
	p.volume_db = vol
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()

func play_music() -> void:
	if audio_enabled and not music.playing:
		music.play()

func set_sound(on: bool) -> void:
	sound_on = on
	AudioServer.set_bus_mute(0, not on)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "on", on)
	cfg.save(SETTINGS)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		sound_on = cfg.get_value("audio", "on", true)
	AudioServer.set_bus_mute(0, not sound_on)

func go_to_menu() -> void:
	get_tree().paused = false
	in_dialogue = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

## Клавіші керування. Можна також налаштувати в Project > Project Settings > Input Map.
func _setup_inputs() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J],
		"interact": [KEY_E, KEY_ENTER],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func roll_catch() -> Dictionary:
	var total := 0
	for c in CATCH:
		total += c["weight"]
	var r := randi() % total
	for c in CATCH:
		r -= c["weight"]
		if r < 0:
			return c
	return CATCH[0]

func add_catch(item: Dictionary) -> void:
	if item["value"] > 0:
		fish_count += 1
		fish_value += item["value"]
	fish_changed.emit(fish_count, fish_value)

## Продати весь улов — повертає скільки золота отримано
func sell_fish() -> int:
	var earned := fish_value
	add_gold(earned)
	fish_count = 0
	fish_value = 0
	fish_changed.emit(fish_count, fish_value)
	return earned

func show_toast(text: String) -> void:
	toast.emit(text)

func start_dialogue(speaker: String, lines: PackedStringArray) -> void:
	in_dialogue = true
	dialogue_started.emit(speaker, lines)

func end_dialogue() -> void:
	in_dialogue = false
	dialogue_finished.emit()

func restart() -> void:
	get_tree().paused = false
	gold = 0
	fish_count = 0
	fish_value = 0
	in_dialogue = false
	get_tree().call_deferred("reload_current_scene")
