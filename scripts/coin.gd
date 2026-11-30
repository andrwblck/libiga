extends Area2D
## Монета: гравець підбирає при дотику.

@export var value := 1

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var tw := create_tween().set_loops()
	tw.tween_property($Sprite, "position:y", -4.0, 0.4)
	tw.tween_property($Sprite, "position:y", 0.0, 0.4)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		Game.add_gold(value)
		Game.sfx("coin")
		queue_free()
