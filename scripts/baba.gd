extends StaticBody2D
## Баба Галя: продає насіння і купує урожай з городу.

var anim := 0.0
var met := false
var npc_name := "Баба Галя"

@onready var sprite: Sprite2D = $Sprite

func _process(delta: float) -> void:
	anim += delta
	sprite.frame = int(anim * 1.2) % 2

func talk() -> void:
	if not met:
		met = true
		Game.start_dialogue("Баба Галя", PackedStringArray([
			"Ой, сонечко, нарешті городом займешся!",
			"E на лунці: сапою скопай, посади, полий з лійки. Воду набирай у бочці.",
			"Бур'ян виполи, від колорадів обприскай. Росте тільки полите — за ніч.",
			"Поспати можна біля дверей хати. Q — вибрати насіння. Насіння продам, урожай куплю!",
		]))
		return
	var ui := get_tree().get_first_node_in_group("ui")
	if ui:
		ui.open_shop()
