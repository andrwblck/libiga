extends StaticBody2D
## Дід Петро: дає квест на слизнів і купує рибу.

@export var npc_name := "Дід Петро"
@export var reward := 30

var quest_done := false
var anim := 0.0

@onready var sprite: Sprite2D = $Sprite

func _process(delta: float) -> void:
	anim += delta
	sprite.frame = int(anim * 1.5) % 2  # дихає

func talk() -> void:
	var lines := PackedStringArray()
	if Game.fish_value > 0:
		var n := Game.fish_count
		var earned := Game.sell_fish()
		Game.sfx("coin")
		lines.append("Ого, %d риб! Беру все за %d золота." % [n, earned])
	elif Game.fish_count == 0 and quest_done:
		lines.append("Будеш на ставку — неси рибу, куплю.")
	var slimes_left := get_tree().get_nodes_in_group("enemies").size()
	if quest_done:
		lines.append("Дякую ще раз! Тепер на луках спокійно.")
	elif slimes_left == 0:
		quest_done = true
		Game.add_gold(reward)
		Game.sfx("quest")
		lines.append("Ти розігнав усіх слизнів! Тримай %d золота." % reward)
	else:
		lines.append("Здоров, сусіде! Слизні знову лізуть на луки.")
		lines.append("Їх ще %d. Жбурляй у них баклажки (ПРОБІЛ)!" % slimes_left)
		lines.append("А на ставку можна рибалити — підійди до води і тисни E.")
		lines.append("І пригляди за своїм чау-чау — підійди і E, посадиш на плечі.")
	Game.start_dialogue(npc_name, lines)
