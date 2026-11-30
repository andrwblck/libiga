extends CharacterBody2D
## Гравець: рух, кидок баклажкою (ПРОБІЛ), розмова з NPC і риболовля біля ставка (E).

@export var speed := 110.0
@export var max_hp := 6
@export var throw_cooldown := 0.45

# кадри в assets/player.png
const FRAME_IDLE := 0
const FRAMES_WALK := [1, 2]
const FRAMES_FLEX := [3, 4, 5]
const BOTTLE := preload("res://scripts/bottle.gd")
const BOBBER_TEX := preload("res://assets/bobber.png")
const FISH_TEX := preload("res://assets/fish.png")

enum Fishing { NONE, WAITING, BITE }

var hp := max_hp
var facing := Vector2.DOWN
var anim_time := 0.0
var attack_cooldown := 0.0
var invincible := 0.0
var knockback := Vector2.ZERO
var flex_time := 0.0
var flex_frame := 3

var fishing := Fishing.NONE
var fish_timer := 0.0
var bobber: Sprite2D
var fishing_line: Line2D
var bobber_spot := Vector2.ZERO
var alert := Label.new()
var catch_icon := Sprite2D.new()

@onready var sprite: Sprite2D = $Sprite

func _ready() -> void:
	hp = max_hp
	Game.hp_changed.emit(hp, max_hp)
	alert.text = "!"
	alert.add_theme_font_size_override("font_size", 20)
	alert.add_theme_color_override("font_color", Color("ffe04a"))
	alert.add_theme_color_override("font_outline_color", Color("18141c"))
	alert.add_theme_constant_override("outline_size", 4)
	alert.position = Vector2(-5, -72)
	alert.hide()
	add_child(alert)
	catch_icon.position = Vector2(0, -60)
	catch_icon.hide()
	add_child(catch_icon)

func _physics_process(delta: float) -> void:
	attack_cooldown = max(attack_cooldown - delta, 0.0)
	flex_time = max(flex_time - delta, 0.0)
	invincible = max(invincible - delta, 0.0)
	sprite.visible = invincible <= 0.0 or int(invincible * 20) % 2 == 0

	var input := Vector2.ZERO
	if not Game.in_dialogue and fishing == Fishing.NONE:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	velocity = input * speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 600 * delta)
	move_and_slide()

	if input != Vector2.ZERO:
		# напрямок погляду — по більшій осі
		facing = Vector2(signf(input.x), 0) if absf(input.x) > absf(input.y) else Vector2(0, signf(input.y))
		anim_time += delta
	else:
		anim_time = 0.0
	_update_sprite()
	_update_fishing(delta)

func _unhandled_input(event: InputEvent) -> void:
	if Game.in_dialogue:
		return
	var act := event.is_action_pressed("attack")
	var talk := event.is_action_pressed("interact")
	if not (act or talk):
		return
	get_viewport().set_input_as_handled()
	if fishing != Fishing.NONE:
		_reel_in()
	elif act and attack_cooldown <= 0.0:
		_throw_bottle()
	elif talk:
		_interact()

func _update_sprite() -> void:
	# малюнки дивляться праворуч; для руху вліво дзеркалимо
	if facing.x != 0:
		sprite.flip_h = facing.x < 0
	if flex_time > 0.0:
		sprite.frame = flex_frame
	elif anim_time > 0.0:
		sprite.frame = FRAMES_WALK[int(anim_time * 6) % 2]
	else:
		sprite.frame = FRAME_IDLE

# ---------------------------------------------------------------- кидок
func _throw_bottle() -> void:
	attack_cooldown = throw_cooldown
	flex_time = 0.22
	flex_frame = FRAMES_FLEX.pick_random()
	var b = BOTTLE.new()
	b.dir = facing
	b.position = position + facing * 10
	get_parent().add_child(b)

# ---------------------------------------------------------------- розмова і риболовля
func _interact() -> void:
	for n in get_tree().get_nodes_in_group("npcs"):
		var npc = n
		if npc.global_position.distance_to(global_position) < 48:
			npc.talk()
			return
	for w in get_tree().get_nodes_in_group("water"):
		var water = w
		if water.can_fish_from(global_position):
			_start_fishing(water.cast_point(global_position))
			return

func _start_fishing(spot: Vector2) -> void:
	fishing = Fishing.WAITING
	fish_timer = randf_range(1.5, 4.5)
	bobber_spot = spot
	facing = Vector2(signf(spot.x - global_position.x), 0) if absf(spot.x - global_position.x) > 4 else facing
	bobber = Sprite2D.new()
	bobber.texture = BOBBER_TEX
	bobber.position = spot
	bobber.z_index = 1
	get_parent().add_child(bobber)
	fishing_line = Line2D.new()
	fishing_line.width = 1.0
	fishing_line.default_color = Color(0.95, 0.95, 0.9, 0.8)
	fishing_line.z_index = 1
	get_parent().add_child(fishing_line)
	Game.show_toast("Закинув вудку... чекай на «!» і тисни E")

func _update_fishing(delta: float) -> void:
	if fishing == Fishing.NONE:
		return
	fish_timer -= delta
	var t := Time.get_ticks_msec() / 1000.0
	if fishing == Fishing.WAITING:
		bobber.position = bobber_spot + Vector2(0, sin(t * 3.0) * 1.0)
		if fish_timer <= 0.0:
			fishing = Fishing.BITE
			fish_timer = 0.9  # час на реакцію
			alert.show()
	else:
		bobber.position = bobber_spot + Vector2(0, 3 + sin(t * 30.0) * 1.5)
		if fish_timer <= 0.0:
			Game.show_toast("Риба зірвалась...")
			_stop_fishing()
			return
	var rod_tip := global_position + Vector2(18 * (-1 if sprite.flip_h else 1), -40)
	fishing_line.points = PackedVector2Array([rod_tip, (rod_tip + bobber.position) / 2 + Vector2(0, 10), bobber.position])

func _reel_in() -> void:
	if fishing == Fishing.BITE:
		var item := Game.roll_catch()
		Game.add_catch(item)
		if item["value"] > 0:
			Game.show_toast("Спіймав: %s! (+%d до улову)" % [item["name"], item["value"]])
		else:
			Game.show_toast("Спіймав... %s. Ну хоч не порожньо" % item["name"])
		_show_catch(item["frame"])
	else:
		Game.show_toast("Змотав вудку")
	_stop_fishing()

func _stop_fishing() -> void:
	fishing = Fishing.NONE
	alert.hide()
	if bobber:
		bobber.queue_free()
		bobber = null
	if fishing_line:
		fishing_line.queue_free()
		fishing_line = null

func _show_catch(frame: int) -> void:
	var at := AtlasTexture.new()
	at.atlas = FISH_TEX
	at.region = Rect2(frame * 32, 0, 32, 16)
	catch_icon.texture = at
	catch_icon.show()
	flex_time = 1.2
	flex_frame = 4
	get_tree().create_timer(1.5).timeout.connect(catch_icon.hide)

# ---------------------------------------------------------------- здоров'я
func take_damage(amount: int, from_dir: Vector2) -> void:
	if invincible > 0.0:
		return
	if fishing != Fishing.NONE:
		_stop_fishing()
	hp -= amount
	invincible = 1.0
	knockback = from_dir.normalized() * 240
	Game.hp_changed.emit(hp, max_hp)
	if hp <= 0:
		Game.restart()

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	Game.hp_changed.emit(hp, max_hp)
