extends StaticBody2D
## Бурчун — зелений кошлатий буркотун біля ратуші. Ненавидить зиму і свята.
## Купує рибу з ополонок — гривні йдуть на банку.

@export var npc_name := "Бурчун"

var met := false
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
		lines.append("Хм. %d риб. Гаразд, %s на банку. І не кажи нікому, що я добрий." % [n, Game.money(earned)])
	elif not met:
		met = true
		lines.append("Ненавиджу зиму. І свята. І ялинку на площі — блимає.")
		lines.append("Риби хочу. Ополонки є на ставках: великий — на схід від центру, ще кілька — на півночі.")
		lines.append("Принесеш — заплачу. Гроші підуть на банку, на Новій Пошті замовиш щось для наших.")
	else:
		lines.append("Без риби не підходь. Ополонки — на ставках. Іди, іди.")
	Game.start_dialogue(npc_name, lines)
