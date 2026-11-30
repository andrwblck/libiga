extends StaticBody2D
## NPC з простим квестом: перебити всіх слизнів.

@export var npc_name := "Староста"
@export var reward := 20

var quest_done := false

func talk() -> void:
	var lines: PackedStringArray
	var slimes_left := get_tree().get_nodes_in_group("enemies").size()
	if quest_done:
		lines = PackedStringArray(["Дякую ще раз, герою!", "Тепер у селі спокійно."])
	elif slimes_left == 0:
		quest_done = true
		Game.add_gold(reward)
		lines = PackedStringArray(["Ти знищив усіх слизнів!", "Ось твоя нагорода: %d золота." % reward])
	else:
		lines = PackedStringArray([
			"Привіт, мандрівнику!",
			"Слизні заполонили наші луки...",
			"Залишилось ще %d. Прожени їх (ПРОБІЛ — атака)." % slimes_left,
		])
	Game.start_dialogue(npc_name, lines)
