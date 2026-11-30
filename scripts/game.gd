extends Node
## Глобальний стан гри (autoload "Game"). Доступний з будь-якого скрипта як Game.gold тощо.

signal gold_changed(value: int)
signal hp_changed(hp: int, max_hp: int)
signal fish_changed(count: int, value: int)
signal toast(text: String)
signal dialogue_started(speaker: String, lines: PackedStringArray)
signal dialogue_finished

## Що можна спіймати: назва, кадр у assets/fish.png, ціна, шанс (вага)
const CATCH := [
	{"name": "Карась", "frame": 0, "value": 5, "weight": 45},
	{"name": "Окунь", "frame": 1, "value": 8, "weight": 28},
	{"name": "Щука", "frame": 2, "value": 20, "weight": 12},
	{"name": "Сом", "frame": 3, "value": 50, "weight": 4},
	{"name": "Старий кросівок", "frame": 4, "value": 0, "weight": 11},
]

var gold := 0
var fish_count := 0
var fish_value := 0
var in_dialogue := false

func _ready() -> void:
	_setup_inputs()

## Клавіші керування. Можна також налаштувати в Project > Project Settings > Input Map.
func _setup_inputs() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J],
		"interact": [KEY_E, KEY_ENTER],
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
	gold = 0
	fish_count = 0
	fish_value = 0
	in_dialogue = false
	get_tree().call_deferred("reload_current_scene")
