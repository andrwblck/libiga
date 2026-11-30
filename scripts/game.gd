extends Node
## Глобальний стан гри (autoload "Game"). Доступний з будь-якого скрипта як Game.gold тощо.

signal gold_changed(value: int)
signal hp_changed(hp: int, max_hp: int)
signal dialogue_started(speaker: String, lines: PackedStringArray)
signal dialogue_finished

var gold := 0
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

func start_dialogue(speaker: String, lines: PackedStringArray) -> void:
	in_dialogue = true
	dialogue_started.emit(speaker, lines)

func end_dialogue() -> void:
	in_dialogue = false
	dialogue_finished.emit()

func restart() -> void:
	gold = 0
	in_dialogue = false
	get_tree().call_deferred("reload_current_scene")
