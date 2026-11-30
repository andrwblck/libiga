extends StaticBody2D
## Бурчун — зелений кошлатий буркотун. Ненавидить зиму, свята і мишей.
## Купує рибу і дає квест: прогнати мишей з городу.

@export var npc_name := "Бурчун"
@export var reward := 40
const GOAL := 6

var quest_done := false
var anim := 0.0

@onready var sprite: Sprite2D = $Sprite

func _process(delta: float) -> void:
	anim += delta
	sprite.frame = int(anim * 1.5) % 2  # бурчить і переминається

func talk() -> void:
	var lines := PackedStringArray()
	if Game.fish_value > 0:
		var n := Game.fish_count
		var earned := Game.sell_fish()
		Game.sfx("coin")
		lines.append("Хм. %d риб. Гаразд, %d золота. І не кажи нікому, що я добрий." % [n, earned])
	if quest_done:
		lines.append("Мишей нема, свята нема — ідеально. Йди собі.")
		lines.append("І гірлянду свою вимкни. Блимає.")
	elif Game.mice_caught >= GOAL:
		quest_done = true
		Game.add_gold(reward)
		Game.sfx("quest")
		lines.append("Ти прогнав %d мишей? Тримай %d золота. Не звикай." % [Game.mice_caught, reward])
	else:
		lines.append("Ненавиджу зиму. І свята. І гірлянду на твоїй хаті.")
		lines.append("Але мишей ненавиджу найбільше — гризуть твої огірки, а хрумтять мені під вухом.")
		lines.append("Прожени %d мишей банками з городу. Поки що: %d." % [GOAL, Game.mice_caught])
		lines.append("Рибу з ополонки неси — куплю. Неохоче.")
	Game.start_dialogue(npc_name, lines)
