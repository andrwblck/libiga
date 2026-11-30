extends Node
## Глобальний стан гри (autoload "Game"). Доступний з будь-якого скрипта як Game.gold тощо.

signal gold_changed(value: int)
signal hp_changed(hp: int, max_hp: int)
signal fish_changed(count: int, value: int)
signal toast(text: String)
signal dialogue_started(speaker: String, lines: PackedStringArray)
signal dialogue_finished
signal inventory_changed
signal day_changed(day: int)

## Город. Справжні сорти, які продають в Україні.
## days — скільки политих днів до врожаю, seed — ціна насіння, sell — ціна за 1 шт., yield — скільки збираєш,
## pest — чи любить цю культуру колорадський жук, idx — ряд у assets/crops.png і кадр в іконках
const CROPS := {
	"radish": {"idx": 0, "short": "Редиска", "name": "Редиска «18 днів»", "days": 1, "seed": 3, "sell": 5, "yield": 3, "pest": false,
		"joke": "Обіцяли 18 днів, а вона за ніч вигналась!"},
	"cucumber": {"idx": 1, "short": "Огірок", "name": "Огірок «Зятьок F1»", "days": 2, "seed": 5, "sell": 6, "yield": 3, "pest": false,
		"joke": "Зятьок вродив — теща буде задоволена."},
	"zucchini": {"idx": 2, "short": "Кабачок", "name": "Кабачок «Цукеша»", "days": 3, "seed": 6, "sell": 11, "yield": 2, "pest": false,
		"joke": "Цукеша! Буде ікра на всю зиму."},
	"tomato": {"idx": 3, "short": "Помідор", "name": "Помідор «Пузата хата»", "days": 3, "seed": 8, "sell": 12, "yield": 3, "pest": true,
		"joke": "Пузаті, як і обіцяли на пакетику."},
	"potato": {"idx": 4, "short": "Картопля", "name": "Картопля «Синеглазка»", "days": 4, "seed": 6, "sell": 7, "yield": 5, "pest": true,
		"joke": "Синеглазка вродила — колорадам дуля!"},
	"watermelon": {"idx": 5, "short": "Кавун", "name": "Кавун «Огоньок»", "days": 5, "seed": 15, "sell": 75, "yield": 1, "pest": false,
		"joke": "Кавун «Огоньок» — солодкий, аж горить!"},
}
const CROP_ORDER := ["radish", "cucumber", "zucchini", "tomato", "potato", "watermelon"]
const CAN_MAX := 12
const DAY_START := 6.0
const HOURS_PER_SEC := 18.0 / 240.0  # доба (6:00 → 24:00) триває 4 хвилини

var seeds := {}
var produce := {}
var selected_seed := "radish"
var water := 0
var day := 1
var hour := 7.0
var playing := false
var mice_caught := 0
var reputation := 50   # репутація стрімера (0..100)

# ---------------------------------------------------------------- банка, онлайн-магазин, пікап
## «Банка» — збір зі стріму (гривні). З неї платимо в онлайн-магазині. Ціни — приблизні.
const SHOP_ITEMS := {
	"armor": {"icon": 0, "short": "Бронік", "name": "Бронежилет (плитоноска + плити)", "price": 18000},
	"mavic": {"icon": 1, "short": "Мавік", "name": "Дрон «Мавік»", "price": 85000},
	"boots": {"icon": 2, "short": "Чоботи", "name": "Тактичні чоботи", "price": 4500},
	"tyre": {"icon": 3, "short": "Шина", "name": "Шина позашляхова R16", "price": 4200},
	"wheel": {"icon": 4, "short": "Колесо", "name": "Колесо в зборі (диск + шина)", "price": 9800},
}
const SHOP_ORDER := ["armor", "mavic", "boots", "tyre", "wheel"]
## Подарунки для шафи — колекційні речі з власною картинкою (assets/gifts/, малює tools/gen_gifts.py)
const GIFTS := {
	"woody_pop": {"short": "Вуді №487", "name": "Фігурка «Вуді Вудпекер» №487 у коробці",
		"desc": "Вінілова фігурка дятла, серія Animation. Не розпакована!", "tex": "res://assets/gifts/woody_pop.png"},
	"leb1ga_pop": {"short": "Leb1ga №01", "name": "Фанко-фігурка «Leb1ga» №01",
		"desc": "Капелюх, кучері, тапки-рибки, золотий ключ і скриня. На підставці — табличка «Leb1ga».", "tex": "res://assets/gifts/leb1ga_pop.png"},
	"raptor": {"short": "Раптор", "name": "Ароматизатор «Раптор» на підставці",
		"desc": "Білий пікап з двома темно-синіми смугами. Чіпляєш у машину — і пахне.", "tex": "res://assets/gifts/raptor.png"},
	"gun_man": {"short": "З пістолетом", "name": "Фігурка «Чоловік у костюмі з пістолетом»",
		"desc": "Чорний костюм, водолазка, усмішка. В одній руці горнятко, в другій — пістолет.", "tex": "res://assets/gifts/gun_man.png"},
	"knit_pillow": {"short": "Подушка", "name": "В'язана подушка «Пляжний сезон»",
		"desc": "Сіра в'язана подушка з формами в помаранчевому в'язаному купальнику. Ручна робота!", "tex": "res://assets/gifts/knit_pillow.png"},
	"dog_books": {"short": "Пес з клешнею", "name": "Фігурка «Наш чау-чау на книжках»",
		"desc": "Пухнастий пес сидить на стосі книжок і гордо тримає в зубах клешню краба.", "tex": "res://assets/gifts/dog_books.png"},
	"book_fish": {"short": "Риба навколо нас", "name": "Книга «Риба навколо нас»",
		"desc": "Величезна риба несе героя крізь космос.", "tex": "res://assets/gifts/book_fish.png"},
	"book_legion": {"short": "Ми Легіон", "name": "Книга «Ми Легіон (Ми чат)» — Денніс І. Тейлор",
		"desc": "Кораблі над планетою, а навколо чат: «МІШААА», «ОГО!!!», «ПОЛЕТІЛИ».", "tex": "res://assets/gifts/book_legion.png"},
	"book_wof": {"short": "Гав-дзяв", "name": "Книга «Гав-дзяв — сказав Майкл»",
		"desc": "Пухнастий рудий пес на обкладинці і сліди лапок.", "tex": "res://assets/gifts/book_wof.png"},
	"book_misha": {"short": "Мішаленд", "name": "Книга «Мішаленд» — Марк-Уве Клінг",
		"desc": "«Ваша необхідна посилка від…» Чоловік у костюмі з фіолетовим раком.", "tex": "res://assets/gifts/book_misha.png"},
}
## Що вже стоїть у шафі на початку гри. Нове сюди — з'явиться і в старих збереженнях (один раз).
const START_GIFTS := {"leb1ga_pop": 1, "raptor": 1, "gun_man": 1, "knit_pillow": 1, "woody_pop": 1, "dog_books": 1, "book_fish": 1, "book_legion": 1, "book_wof": 1, "book_misha": 1}
const DELIVERY_HOURS := 3.0
const CAR_SLOTS := 20
var bank := 0              # гривні на банці
var orders: Array = []     # [{item, arrive}] — arrive у годинах від початку гри
var home_items: Array = [] # отримані посилки, ще не в машині
var gifts := {}             # подарунки в шафі: id -> кількість
var gifts_granted: Array = []  # які стартові подарунки вже видано (щоб нові дійшли і в старі збереження)
var car_slots: Array = []  # 20 слотів пікапа ("" — порожньо)

func abs_hour() -> float:
	return day * 24.0 + hour

## «18 000 грн»
static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out + " грн"

func add_bank(n: int) -> void:
	bank += n
	inventory_changed.emit()

func buy_online(id: String) -> bool:
	var price: int = SHOP_ITEMS[id]["price"]
	if bank < price:
		return false
	bank -= price
	orders.append({"item": id, "arrive": abs_hour() + DELIVERY_HOURS})
	inventory_changed.emit()
	return true

func arrived_count() -> int:
	var n := 0
	for o in orders:
		if abs_hour() >= o["arrive"]:
			n += 1
	return n

## Забрати одну прибулу посилку (повертає id товару або "")
func pick_up_parcel() -> String:
	for i in orders.size():
		if abs_hour() >= orders[i]["arrive"]:
			var item: String = orders[i]["item"]
			orders.remove_at(i)
			home_items.append(item)
			inventory_changed.emit()
			return item
	return ""

func load_into_car(home_index: int) -> bool:
	var slot := car_slots.find("")
	if slot == -1 or home_index < 0 or home_index >= home_items.size():
		return false
	car_slots[slot] = home_items[home_index]
	home_items.remove_at(home_index)
	inventory_changed.emit()
	return true

# ---------------------------------------------------------------- поїздка «В дорогу»
var delivered_total := 0

func cargo_count() -> int:
	return CAR_SLOTS - car_slots.count("")

func start_drive() -> bool:
	if cargo_count() == 0:
		return false
	save_game()
	playing = false
	in_dialogue = false
	change_scene("res://scenes/drive.tscn")
	return true

## Зміна сцени — відкладено, після того як поточне натискання/дотик повністю оброблено.
## (Інакше Godot 4.3 видаляє сцену посеред обробки дотику і пише помилку "!is_inside_tree()".)
func change_scene(path: String) -> void:
	get_tree().call_deferred("change_scene_to_file", path)

## Записує результат поїздки: довезене — віддали військовим, втрачене — пропало; кузов порожній
func store_drive_result(delivered: Array) -> void:
	car_slots.fill("")
	delivered_total += delivered.size()
	reputation = mini(100, reputation + delivered.size() * 2)
	hour = minf(hour + 2.0, 23.5)
	var data := load_save()
	data["version"] = SAVE_VERSION
	data["car_slots"] = car_slots
	data["delivered_total"] = delivered_total
	data["reputation"] = reputation
	data["hour"] = hour
	_write_save(data)

func finish_drive(delivered: Array) -> void:
	var total := cargo_count()
	store_drive_result(delivered)
	return_note = "Вдома. Довезено військовим: %d з %d" % [delivered.size(), total] if delivered.size() > 0 \
		else "Вдома. Цього разу вантаж не доїхав..."
	continue_game()

func finish_drive_abort() -> void:
	return_note = "Повернувся додому — вантаж лишився в пікапі"
	continue_game()  # нічого не змінилось — вантаж лишився в машині

func unload_slot(slot: int) -> void:
	if car_slots[slot] != "":
		home_items.append(car_slots[slot])
		car_slots[slot] = ""
		inventory_changed.emit()

## Що можна спіймати: назва, кадр у assets/fish.png, ціна, шанс (вага),
## difficulty — наскільки важко виважити (0 легко … 1 дуже важко)
const CATCH := [
	{"name": "Карась", "frame": 0, "value": 5, "weight": 45, "difficulty": 0.25},
	{"name": "Окунь", "frame": 1, "value": 8, "weight": 28, "difficulty": 0.45},
	{"name": "Щука", "frame": 2, "value": 20, "weight": 12, "difficulty": 0.75},
	{"name": "Сом", "frame": 3, "value": 50, "weight": 4, "difficulty": 0.95},
	{"name": "Старий кросівок", "frame": 4, "value": 0, "weight": 11, "difficulty": 0.1},
]

var gold := 0
var fish_count := 0
var fish_value := 0
var in_dialogue := false
var tutorial  # вікно інструкцій (scripts/tutorial.gd)
var tutorials_seen := {}
var tutorials_enabled := true  # автотест вимикає
var sound_on := true   # увесь звук (шина Master)
var music_on := true   # тільки музика

const SETTINGS := "user://settings.cfg"
const SFX := ["bark", "bite", "cast", "catch", "click", "coin", "fail", "glass", "hit", "hurt",
	"pickup", "putdown", "quest", "reel", "slime_die", "splash", "talk", "throw",
	"dig", "water", "pluck", "spray", "harvest", "plant", "sleep", "squeak", "boom",
	"step_snow1", "step_snow2", "step_snow3", "step_stone1", "step_stone2", "step_stone3", "step_wood1", "step_wood2"]
const HEAR_DIST := 360.0  # далі цієї відстані від героя звук не чути

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var music := AudioStreamPlayer.new()
# без екрана (автотест на GitHub) звук не граємо — там немає звукової карти
var audio_enabled := DisplayServer.get_name() != "headless"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # звук і меню працюють і на паузі
	reset_farm()
	_setup_inputs()
	AudioServer.set_bus_mute(0, false)
	_load_settings()
	tutorial = preload("res://scripts/tutorial.gd").new()
	add_child(tutorial)
	for n in SFX:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var track: AudioStreamWAV = load("res://assets/sfx/music.wav")
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD  # мелодія по колу (вбудоване зациклення WAV)
	track.loop_begin = 0
	track.loop_end = int(track.get_length() * track.mix_rate)  # кінець треку в семплах
	music.stream = track
	music.volume_db = -6.0
	add_child(music)

func _exit_tree() -> void:
	# зупиняємо звук перед виходом, щоб рушій коректно звільнив аудіо
	music.stop()
	for p in _players:
		p.stop()

# ---------------------------------------------------------------- звук
## Програти звук. at — де він лунає у світі (тихіше, якщо далеко від героя).
## Звук вмикається/вимикається прапорцями, а не шинами: у браузері Godot 4.3 грає звуки
## «семплами», і зміни шин під час гри там ненадійні (через це звук зникав).
func sfx(sound: String, at: Vector2 = Vector2.INF, extra_db := 0.0) -> void:
	if not audio_enabled or not sound_on or not _streams.has(sound):
		return
	var vol := 0.0
	if at != Vector2.INF:
		var hero = get_tree().get_first_node_in_group("player")
		if hero:
			var d: float = hero.global_position.distance_to(at)
			if d > HEAR_DIST:
				return
			vol = linear_to_db(1.0 - d / HEAR_DIST * 0.85)
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sound]
	p.volume_db = vol + extra_db
	p.play()

func play_music() -> void:
	if audio_enabled and sound_on and music_on and not music.playing:
		music.play()

## Показати інструкцію, якщо її ще не бачили (true — показали)
func tutorial_once(id: String) -> bool:
	if not tutorials_enabled or tutorials_seen.get(id, false) or tutorial.is_open():
		return false
	tutorials_seen[id] = true
	_save_settings()
	tutorial.open(id)
	return true

func set_sound(on: bool) -> void:
	sound_on = on
	_apply_audio()
	_save_settings()

func set_music(on: bool) -> void:
	music_on = on
	_apply_audio()
	_save_settings()

func _apply_audio() -> void:
	AudioServer.set_bus_mute(0, false)  # Master завжди увімкнений (раніше його могли заглушити)
	if sound_on and music_on:
		play_music()
	else:
		music.stop()
	if not sound_on:
		for p in _players:
			p.stop()

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "on", sound_on)
	cfg.set_value("audio", "music", music_on)
	cfg.set_value("tutorial", "seen", tutorials_seen)
	cfg.save(SETTINGS)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		sound_on = cfg.get_value("audio", "on", true)
		music_on = cfg.get_value("audio", "music", true)
		tutorials_seen = cfg.get_value("tutorial", "seen", {})

# ---------------------------------------------------------------- збереження
## Файл у user:// — у браузері це IndexedDB (як localStorage), на ПК — тека даних гри.
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
var pending_world := {}  # що застосувати до світу, коли він збудується (після «Продовжити»)
var return_note := ""    # що сказати, коли повернулись зі стріму/поїздки

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var world = get_tree().get_first_node_in_group("world")
	if not playing or world == null:
		return
	var data := {
		"version": SAVE_VERSION,
		"gold": gold, "fish_count": fish_count, "fish_value": fish_value,
		"seeds": seeds, "produce": produce, "selected_seed": selected_seed, "water": water,
		"day": day, "hour": hour, "mice_caught": mice_caught, "reputation": reputation,
		"bank": bank, "orders": orders, "home_items": home_items, "car_slots": car_slots, "gifts": gifts, "gifts_granted": gifts_granted,
		"delivered_total": delivered_total,
		"world": world.save_state(),
	}
	_write_save(data)

func _write_save(data: Dictionary) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

# ---------------------------------------------------------------- стрім
## У хаті: зберігаємо світ і переходимо в сцену стріму
func start_stream() -> void:
	save_game()
	playing = false
	in_dialogue = false
	change_scene("res://scenes/stream.tscn")

## Записує результат стріму в збереження (гроші, репутація, +2 години)
func store_stream_result() -> void:
	hour = minf(hour + 2.0, 23.5)
	var data := load_save()
	data["version"] = SAVE_VERSION
	data["gold"] = gold
	data["reputation"] = reputation
	data["bank"] = bank
	data["hour"] = hour
	_write_save(data)

func end_stream(earned: int) -> void:
	store_stream_result()
	return_note = "Стрім завершено: +%s на банку" % money(earned)
	continue_game()

func load_save() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if data is Dictionary and data.get("version", 0) == SAVE_VERSION else {}

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)

## Глобальний стан із збереження; світ (город, герой...) — коли main збудується
func apply_save(data: Dictionary) -> void:
	gold = int(data.get("gold", 0))
	fish_count = int(data.get("fish_count", 0))
	fish_value = int(data.get("fish_value", 0))
	seeds = _int_dict(data.get("seeds", {}), CROPS)
	produce = _int_dict(data.get("produce", {}), CROPS)
	gifts = _int_dict(data.get("gifts", {}), GIFTS)
	gifts_granted = Array(data.get("gifts_granted", gifts.keys()))
	for k in START_GIFTS:  # стартові подарунки, яких ще не видавали цьому збереженню
		if not gifts_granted.has(k):
			gifts[k] = int(gifts.get(k, 0)) + int(START_GIFTS[k])
			gifts_granted.append(k)
	selected_seed = data.get("selected_seed", "radish")
	if not CROPS.has(selected_seed):
		selected_seed = "radish"
	water = int(data.get("water", 0))
	day = int(data.get("day", 1))
	hour = float(data.get("hour", 7.0))
	mice_caught = int(data.get("mice_caught", 0))
	reputation = int(data.get("reputation", 50))
	bank = int(data.get("bank", 0))
	delivered_total = int(data.get("delivered_total", 0))
	orders = []
	for o in data.get("orders", []):
		if o is Dictionary and SHOP_ITEMS.has(o.get("item", "")):
			orders.append({"item": o["item"], "arrive": float(o.get("arrive", 0.0))})
	home_items = Array(data.get("home_items", [])).filter(func(id): return SHOP_ITEMS.has(id))
	car_slots = Array(data.get("car_slots", []))
	car_slots.resize(CAR_SLOTS)
	for i in CAR_SLOTS:
		if not SHOP_ITEMS.has(car_slots[i]):
			car_slots[i] = ""
	pending_world = data.get("world", {})
	in_dialogue = false

func _int_dict(d: Dictionary, known: Dictionary) -> Dictionary:
	var out := {}
	for k in d:  # JSON робить усі числа float — повертаємо цілі; невідомі ключі відкидаємо
		if known.has(k) and int(d[k]) > 0:
			out[k] = int(d[k])
	return out

func continue_game() -> void:
	apply_save(load_save())
	change_scene("res://scenes/main.tscn")

func _notification(what: int) -> void:
	# згорнули вкладку / застосунок, закривають вікно — зберігаємо
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		save_game()

func go_to_menu() -> void:
	save_game()
	get_tree().paused = false
	playing = false
	in_dialogue = false
	change_scene("res://scenes/menu.tscn")

## Клавіші керування. Можна також налаштувати в Project > Project Settings > Input Map.
func _setup_inputs() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J],
		"interact": [KEY_E, KEY_ENTER],
		"pause": [KEY_ESCAPE, KEY_P],
		"next_seed": [KEY_Q, KEY_TAB],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

# ---------------------------------------------------------------- город і час
func reset_farm() -> void:
	mice_caught = 0
	delivered_total = 0
	reputation = 50
	bank = 0
	orders = []
	home_items = []
	gifts = START_GIFTS.duplicate()
	gifts_granted = START_GIFTS.keys()
	car_slots = []
	car_slots.resize(CAR_SLOTS)
	car_slots.fill("")
	seeds = {"radish": 4, "cucumber": 3, "zucchini": 2, "tomato": 2}
	produce = {}
	selected_seed = "radish"
	water = 0
	day = 1
	hour = 7.0

func _process(delta: float) -> void:
	if not playing or get_tree().paused or in_dialogue:
		return
	hour += delta * HOURS_PER_SEC
	if hour >= 24.0:
		show_toast("Опівночі герой заснув просто неба...")
		new_day()

func new_day() -> void:
	day += 1
	hour = DAY_START
	day_changed.emit(day)
	save_game()

func clock_text() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0) / 10 * 10
	return "День %d · %02d:%02d" % [day, h % 24, m]

func cycle_seed() -> void:
	var have := CROP_ORDER.filter(func(id): return seeds.get(id, 0) > 0)
	if have.is_empty():
		show_toast("Насіння нема. Купи у Баби Галі біля городу")
		return
	var i := have.find(selected_seed)
	selected_seed = have[(i + 1) % have.size()]
	inventory_changed.emit()
	show_toast("Садитиму: %s (є %d)" % [CROPS[selected_seed]["name"], seeds[selected_seed]])

func add_item(dict_name: String, id: String, n: int) -> void:
	var d: Dictionary = seeds if dict_name == "seeds" else produce
	d[id] = d.get(id, 0) + n
	if d[id] <= 0:
		d.erase(id)
	inventory_changed.emit()

func produce_value() -> int:
	var total := 0
	for id in produce:
		total += produce[id] * CROPS[id]["sell"]
	return total

func sell_produce() -> int:
	var earned := produce_value()
	produce.clear()
	add_gold(earned)
	inventory_changed.emit()
	return earned

func buy_seed(id: String) -> bool:
	var price: int = CROPS[id]["seed"]
	if gold < price:
		return false
	add_gold(-price)
	add_item("seeds", id, 1)
	if seeds.get(selected_seed, 0) == 0:
		selected_seed = id
	return true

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

func new_game() -> void:
	delete_save()
	pending_world = {}
	return_note = ""
	reset_farm()
	gold = 0
	fish_count = 0
	fish_value = 0
	in_dialogue = false

func restart() -> void:
	# смерть — повертаємось до останнього збереження (якщо є)
	get_tree().paused = false
	var data := load_save()
	if data.is_empty():
		new_game()
	else:
		apply_save(data)
	get_tree().call_deferred("reload_current_scene")
