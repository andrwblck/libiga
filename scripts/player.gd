extends CharacterBody2D
## Гравець: рух, кидок скляною банкою (ПРОБІЛ), розмова з NPC і риболовля біля ставка (E).

@export var speed := 110.0
@export var max_hp := 6
@export var throw_cooldown := 0.5

# кадри в assets/player.png — усі дивляться ПРАВОРУЧ, вліво дзеркалимо
# (див. tools/hero_actions.py)
const FRAME_IDLE := 0
const FRAMES_WALK := [1, 2, 3, 4, 5, 6]
const FRAMES_FLEX := [7, 8, 9]
const FRAME_IDLE_JAR := 10
const FRAMES_WALK_JAR := [11, 12, 13, 14, 15, 16]
const FRAME_WINDUP := 17
const FRAME_THROW := 18
const FRAME_CARRY := 19
const FRAMES_CARRY_WALK := [20, 21, 22, 23, 24, 25]
const WALK_FPS := 10.0
const HAND := Vector2(9, -18)       # права рука стоячого героя відносно ніг (для вудки)
const THROW_HAND := Vector2(20, -23) # кулак на кадрі кидка

const JAR := preload("res://scripts/jar.gd")
const MINIGAME := preload("res://scripts/fishing_minigame.gd")
const BOBBER_TEX := preload("res://assets/bobber.png")
const FISH_TEX := preload("res://assets/fish.png")
const ROD_TEX := preload("res://assets/rod.png")
# інструменти для городу: текстура і точка хвату (де рука)
const TOOLS := {
	"hoe": [preload("res://assets/hoe.png"), Vector2(-5, -30)],
	"can": [preload("res://assets/can.png"), Vector2(-8, -6)],
	"spray": [preload("res://assets/spray.png"), Vector2(-6, -14)],
}

enum Fishing { NONE, CASTING, WAITING, BITE, FIGHT, REELING }
# кути вудки (радіани, 0 — вертикально вгору, + — вперед)
const ROD_REST := 0.75
const ROD_BACK := -1.5
const ROD_UP := -0.35

var hp := max_hp
var facing := Vector2.DOWN
var aim := Vector2.RIGHT   # куди летить банка — останній напрямок руху (8 напрямків)
var anim_time := 0.0
var attack_cooldown := 0.0
var invincible := 0.0
var knockback := Vector2.ZERO
var pose_time := 0.0       # скільки ще тримати «особливий» кадр
var pose_frame := 0
var throw_queued := false

var fishing := Fishing.NONE
var fish_timer := 0.0
var bobber: Sprite2D
var fishing_line: Line2D
var bobber_spot := Vector2.ZERO
var hooked := {}       # що сидить на гачку (запис з Game.CATCH)
var minigame = null    # міні-гра виважування, поки йде боротьба
var alert := Label.new()
var catch_icon := Sprite2D.new()
var rod := Node2D.new()
var carrying_dog = null   # пес на плечах (або null)
var tool := Node2D.new()      # інструмент у руці (сапа, лійка, обприскувач)
var tool_sprite := Sprite2D.new()
var tool_angle := 0.0
var tool_time := 0.0          # поки > 0 — герой працює і стоїть на місці
var rod_angle := 0.0       # кут вудки для героя, що дивиться праворуч; для лівого дзеркалиться
var last_step := -1        # кадр циклу ходьби, на якому вже був звук кроку
var steps_played := 0      # для автотесту
var last_surface := ""     # сніг / бруківка / дерево — для звуку кроків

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
	# вудка: тримається за ручку, обертається навколо руки
	var rs := Sprite2D.new()
	rs.texture = ROD_TEX
	rs.centered = false
	rs.offset = Vector2(-3, -40)
	rod.add_child(rs)
	rod.position = HAND
	rod.hide()
	add_child(rod)
	tool_sprite.centered = false
	tool.add_child(tool_sprite)
	tool.hide()
	add_child(tool)

func _physics_process(delta: float) -> void:
	attack_cooldown = max(attack_cooldown - delta, 0.0)
	pose_time = max(pose_time - delta, 0.0)
	invincible = max(invincible - delta, 0.0)
	tool_time = max(tool_time - delta, 0.0)
	sprite.visible = invincible <= 0.0 or int(invincible * 20) % 2 == 0

	var input := Vector2.ZERO
	if not Game.in_dialogue and fishing == Fishing.NONE and tool_time <= 0.0:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	var spd := speed * (0.8 if carrying_dog else 1.0)
	velocity = input * spd + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 600 * delta)
	move_and_slide()

	if input != Vector2.ZERO:
		aim = input.normalized()
		facing = Vector2(signf(input.x), 0) if absf(input.x) > absf(input.y) else Vector2(0, signf(input.y))
		if absf(input.x) > 0.1:
			sprite.flip_h = input.x < 0
		anim_time += delta
	else:
		anim_time = 0.0

	if throw_queued and pose_time <= 0.0:
		_release_jar()
	_update_sprite()
	_footsteps()
	_update_fishing(delta)

func _unhandled_input(event: InputEvent) -> void:
	if Game.in_dialogue:
		return
	if event.is_action_pressed("next_seed"):
		get_viewport().set_input_as_handled()
		Game.cycle_seed()
		return
	var act := event.is_action_pressed("attack")
	var talk := event.is_action_pressed("interact")
	if not (act or talk):
		return
	get_viewport().set_input_as_handled()
	if tool_time > 0.0:
		return
	if fishing != Fishing.NONE:
		_reel_in()
	elif act and carrying_dog:
		Game.show_toast("Руки зайняті псом. Опусти його — E")
	elif act and attack_cooldown <= 0.0:
		_start_throw()
	elif talk:
		_interact()

## Звук кроку — коли нога торкається землі (кадри 0 і 3 з 6 у циклі ходьби), залежно від поверхні
func _footsteps() -> void:
	if anim_time <= 0.0:
		last_step = -1
		return
	var fps := WALK_FPS * (0.8 if carrying_dog else 1.0)
	var k := int(anim_time * fps) % 6
	if k == last_step:
		return
	last_step = k
	if k != 0 and k != 3:
		return
	var world = get_tree().get_first_node_in_group("world")
	last_surface = world.surface_at(global_position) if world else "snow"
	var n := 2 if last_surface == "wood" else 3
	Game.sfx("step_%s%d" % [last_surface, randi() % n + 1], Vector2.INF, -4.0)
	steps_played += 1

func _update_sprite() -> void:
	var side := -1.0 if sprite.flip_h else 1.0
	rod.scale.x = side
	rod.rotation = rod_angle * side
	rod.position = Vector2(HAND.x * side, HAND.y)
	tool.scale.x = side
	tool.rotation = tool_angle * side
	tool.position = Vector2(HAND.x * side, HAND.y)
	if carrying_dog:
		sprite.frame = FRAMES_CARRY_WALK[int(anim_time * WALK_FPS * 0.8) % 6] if anim_time > 0.0 else FRAME_CARRY
	elif pose_time > 0.0:
		sprite.frame = pose_frame
	elif fishing != Fishing.NONE or tool.visible:
		sprite.frame = FRAME_IDLE  # руки зайняті вудкою чи інструментом, без банки
	elif anim_time > 0.0:
		sprite.frame = FRAMES_WALK_JAR[int(anim_time * WALK_FPS) % 6]
	else:
		sprite.frame = FRAME_IDLE_JAR

func _pose(frame: int, time: float) -> void:
	pose_frame = frame
	pose_time = time

# ---------------------------------------------------------------- кидок банкою
func _start_throw() -> void:
	attack_cooldown = throw_cooldown
	if absf(aim.x) > 0.1:
		sprite.flip_h = aim.x < 0
	_pose(FRAME_WINDUP, 0.12)  # замах
	throw_queued = true

func _release_jar() -> void:
	throw_queued = false
	_pose(FRAME_THROW, 0.2)    # рука вперед
	Game.sfx("throw")
	var j = JAR.new()
	j.dir = aim
	j.position = position + aim * 14
	get_parent().add_child(j)

# ---------------------------------------------------------------- розмова і риболовля
func _interact() -> void:
	if carrying_dog:
		var spot := global_position + aim * 26
		carrying_dog.put_down(spot)
		Game.sfx("putdown")
		carrying_dog = null
		Game.show_toast("Пес знову бігає")
		return
	var near := _nearest_interactable()
	match near[0]:
		"dog":
			var dog = near[1]
			dog.pick_up()
			Game.sfx("pickup")
			carrying_dog = dog
			pose_time = 0.0
			catch_icon.hide()
			Game.show_toast("Пес на плечах! E — опустити")
			return
		"npc":
			near[1].talk()
			return
		"parcel":
			var item := Game.pick_up_parcel()
			if item != "":
				Game.sfx("pickup")
				Game.show_toast("Забрав посилку: %s. Склади в пікап (E біля машини)" % Game.SHOP_ITEMS[item]["short"])
				_pose(FRAME_THROW, 0.3)
			return
		"car":
			var ui_car = get_tree().get_first_node_in_group("ui")
			if ui_car:
				ui_car.car_menu()
			return
		"door":
			var ui = get_tree().get_first_node_in_group("ui")
			if ui:
				ui.house_menu()
			return
	var farm = get_tree().get_first_node_in_group("farm")
	if farm:
		var used: String = farm.interact(self)
		if used != "":
			if used != "none":
				use_tool(used)
			return
	for w in get_tree().get_nodes_in_group("water"):
		var water = w
		if water.can_fish_from(global_position):
			Game.tutorial_once("fishing")  # перший раз — інструкція (гра на паузі, закид після неї)
			_start_fishing(water.cast_point(global_position))
			return
	if farm and farm.AREA.has_point(global_position):
		Game.show_toast("Підійди ближче до лунки — рамка показує, яку обрано")
	elif _dog_within(DOG_REACH * 2.0):
		Game.show_toast("Підійди впритул до пса — тоді E посадить його на плечі")
	else:
		Game.show_toast("Тут нічого робити. Город — ліворуч від хати, риба — у ставку")

const DOG_REACH := 30.0  # з якої відстані E бере пса на плечі

func _dog_within(r: float) -> bool:
	for d in get_tree().get_nodes_in_group("dog"):
		if d.visible and d.global_position.distance_to(global_position) < r:
			return true
	return false

## Що зараз під рукою для E: найближче з урахуванням радіуса дії кожного.
## Так пес, що підбіг, не перебиває двері, машину, посилку чи розмову, якщо стоїш ближче до них.
func _nearest_interactable() -> Array:
	var cands := []
	for d in get_tree().get_nodes_in_group("dog"):
		if d.visible:  # пес зупиняється ~40 px від героя — береться лише впритул, щоб не перебивати город і риболовлю
			cands.append(["dog", d, DOG_REACH])
	for n in get_tree().get_nodes_in_group("npcs"):
		cands.append(["npc", n, 48.0])
	for pc in get_tree().get_nodes_in_group("parcels"):
		cands.append(["parcel", pc, 36.0])
	for kind in ["car", "door"]:
		var m = get_tree().get_first_node_in_group(kind)
		if m:
			cands.append([kind, m, 85.0 if kind == "car" else 46.0])
	var best := ["", null]
	var best_k := 1.0
	for c in cands:
		var k: float = c[1].global_position.distance_to(global_position) / c[2]
		if k < best_k:
			best_k = k
			best = [c[0], c[1]]
	return best

# ---------------------------------------------------------------- інструменти городу
func use_tool(kind: String) -> void:
	if kind == "hand":  # садити, полоти, збирати — руками
		_pose(FRAME_THROW, 0.3)
		tool_time = 0.3
		return
	var def: Array = TOOLS[kind]
	tool_sprite.texture = def[0]
	tool_sprite.offset = def[1]
	tool.show()
	var tw := create_tween()
	match kind:
		"hoe":  # замах сапою і удар у землю
			tool_time = 0.45
			tool_angle = -2.3
			tw.tween_property(self, "tool_angle", 0.9, 0.18).set_ease(Tween.EASE_IN)
			tw.tween_callback(_particles.bind(Color(0.45, 0.3, 0.18), 10, 0.0))
			tw.tween_interval(0.2)
		"can":  # нахиляє лійку, ллється вода
			tool_time = 0.8
			tool_angle = 0.0
			tw.tween_property(self, "tool_angle", 0.7, 0.15)
			tw.tween_callback(_particles.bind(Color(0.55, 0.8, 1.0), 16, 300.0))
			tw.tween_interval(0.55)
		"spray":  # пшик-пшик
			tool_time = 0.7
			tool_angle = 0.35
			tw.tween_callback(_particles.bind(Color(0.95, 0.97, 1.0, 0.8), 14, -30.0))
			tw.tween_interval(0.6)
	tw.tween_callback(_tool_done)

func _tool_done() -> void:
	tool.hide()
	tool_angle = 0.0

func _particles(col: Color, amount: int, grav: float) -> void:
	var p := CPUParticles2D.new()
	p.position = position + aim * 18.0 + Vector2(0, -4 if grav > 0 else -10)
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 0.6
	p.direction = Vector2.UP
	p.spread = 60.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.gravity = Vector2(0, grav)
	p.scale_amount_max = 2.0
	p.color = col
	p.z_index = 1
	get_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)

func _rod_tip() -> Vector2:
	# кінчик вудки у світових координатах
	return rod.global_position + Vector2(0, -40).rotated(rod.rotation)

func _start_fishing(spot: Vector2) -> void:
	fishing = Fishing.CASTING
	bobber_spot = spot
	if absf(spot.x - global_position.x) > 4:
		sprite.flip_h = spot.x < global_position.x
	_update_sprite()
	rod.show()
	rod_angle = ROD_REST
	bobber = Sprite2D.new()
	bobber.texture = BOBBER_TEX
	bobber.hide()
	get_parent().add_child(bobber)
	fishing_line = Line2D.new()
	fishing_line.width = 1.0
	fishing_line.default_color = Color(0.95, 0.95, 0.9, 0.75)
	fishing_line.z_index = 1
	get_parent().add_child(fishing_line)
	# замах назад -> закид вперед -> поплавок летить дугою у воду
	var tw := create_tween()
	tw.tween_property(self, "rod_angle", ROD_BACK, 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "rod_angle", ROD_REST, 0.12)
	tw.tween_callback(_bobber_out)
	tw.tween_method(_bobber_fly, 0.0, 1.0, 0.5)
	tw.tween_callback(_bobber_landed)
	Game.sfx("cast")
	Game.show_toast("Закинув! Чекай «!» і тисни E")

func _bobber_out() -> void:
	bobber.show()
	bobber.position = _rod_tip()

func _bobber_fly(t: float) -> void:
	var p := _rod_tip().lerp(bobber_spot, t)
	p.y -= sin(t * PI) * 40.0
	bobber.position = p

func _bobber_landed() -> void:
	fishing = Fishing.WAITING
	fish_timer = randf_range(2.0, 5.0)
	Game.sfx("splash")
	_splash(bobber_spot)

func _update_fishing(delta: float) -> void:
	if fishing == Fishing.NONE:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if fishing == Fishing.WAITING:
		fish_timer -= delta
		bobber.position = bobber_spot + Vector2(0, sin(t * 3.0))
		rod_angle = ROD_REST + sin(t * 1.5) * 0.03
		if fish_timer <= 0.0:
			fishing = Fishing.BITE
			fish_timer = 0.9  # час на реакцію
			alert.show()
			Game.sfx("bite")
			_splash(bobber_spot)
	elif fishing == Fishing.FIGHT:
		# вудка гнеться і смикається, поплавок водить під водою
		var pull := 0.0
		if is_instance_valid(minigame):
			pull = 0.25 if minigame.holding else 0.05
		rod_angle = ROD_REST - pull + sin(t * 30.0) * 0.06
		bobber.position = bobber_spot + Vector2(sin(t * 3.1) * 6.0, 4 + cos(t * 2.3) * 3.0)
	elif fishing == Fishing.BITE:
		fish_timer -= delta
		bobber.position = bobber_spot + Vector2(sin(t * 25.0) * 1.5, 4)  # поплавок тоне
		rod_angle = ROD_REST + 0.15 + sin(t * 40.0) * 0.08           # вудка гнеться
		if fish_timer <= 0.0:
			Game.show_toast("Риба зірвалась...")
			Game.sfx("fail")
			_reel(false)
			return
	if fishing_line and bobber and bobber.visible:
		var tip := _rod_tip()
		var sag := 6.0 if fishing == Fishing.WAITING else 0.0
		fishing_line.points = PackedVector2Array([tip, (tip + bobber.position) / 2 + Vector2(0, sag), bobber.position])
	elif fishing_line:
		fishing_line.points = PackedVector2Array()

func _reel_in() -> void:
	if fishing == Fishing.BITE:
		_hook()
	elif fishing == Fishing.WAITING:
		Game.show_toast("Змотав вудку")
		Game.sfx("click")
		_reel(false)

## Підсічка вдалась — починається виважування
func _hook() -> void:
	fishing = Fishing.FIGHT
	alert.hide()
	hooked = Game.roll_catch()
	minigame = MINIGAME.new()
	minigame.setup(hooked["difficulty"], hooked["frame"])
	minigame.finished.connect(_on_fight_done)
	var ui := get_tree().get_first_node_in_group("ui")
	(ui if ui else get_parent()).add_child(minigame)
	Game.show_toast("Підсік! Тримай рибу в зеленій зоні")

func _on_fight_done(success: bool) -> void:
	minigame = null
	if fishing != Fishing.FIGHT:
		return
	if not success:
		Game.show_toast("Риба зірвалась...")
		Game.sfx("fail")
	_reel(success)

func _reel(caught: bool) -> void:
	fishing = Fishing.REELING
	alert.hide()
	var tw := create_tween()
	tw.tween_property(self, "rod_angle", ROD_UP, 0.15)
	tw.parallel().tween_method(_bobber_back, 0.0, 1.0, 0.35)
	tw.tween_callback(_finish_reel.bind(caught))

func _bobber_back(t: float) -> void:
	if not bobber:
		return
	bobber.position = bobber_spot.lerp(_rod_tip(), t) - Vector2(0, sin(t * PI) * 30.0)
	fishing_line.points = PackedVector2Array([_rod_tip(), bobber.position])

func _finish_reel(caught: bool) -> void:
	_stop_fishing()
	if not caught:
		return
	var item := hooked if not hooked.is_empty() else Game.roll_catch()
	hooked = {}
	Game.add_catch(item)
	if item["value"] > 0:
		Game.sfx("catch")
		Game.show_toast("Спіймав: %s! (+%d до улову)" % [item["name"], item["value"]])
	else:
		Game.sfx("fail")
		Game.show_toast("Спіймав... %s. Ну хоч не порожньо" % item["name"])
	_show_catch(item["frame"])

func _stop_fishing() -> void:
	fishing = Fishing.NONE
	alert.hide()
	if is_instance_valid(minigame):
		minigame.queue_free()
	minigame = null
	rod.hide()
	if bobber:
		bobber.queue_free()
		bobber = null
	if fishing_line:
		fishing_line.queue_free()
		fishing_line = null

func _splash(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.4
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 50.0
	p.gravity = Vector2(0, 200)
	p.color = Color(0.8, 0.93, 1.0, 0.9)
	get_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)

func _show_catch(frame: int) -> void:
	var at := AtlasTexture.new()
	at.atlas = FISH_TEX
	at.region = Rect2(frame * 32, 0, 32, 16)
	catch_icon.texture = at
	catch_icon.show()
	_pose(FRAMES_FLEX[1], 1.2)  # радіє улову
	get_tree().create_timer(1.5).timeout.connect(catch_icon.hide)

# ---------------------------------------------------------------- здоров'я
func take_damage(amount: int, from_dir: Vector2) -> void:
	if invincible > 0.0:
		return
	if fishing != Fishing.NONE:
		_stop_fishing()
	if carrying_dog:  # від удару пес зістрибує
		carrying_dog.put_down(global_position - from_dir.normalized() * 24)
		carrying_dog = null
	hp -= amount
	Game.sfx("hurt")
	invincible = 1.0
	knockback = from_dir.normalized() * 240
	Game.hp_changed.emit(hp, max_hp)
	if hp <= 0:
		Game.restart()

func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	Game.hp_changed.emit(hp, max_hp)
