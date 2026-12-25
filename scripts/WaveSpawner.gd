class_name WaveSpawner
extends Node2D
## Спавнер волн зомби.
##
## Подписывается на DayNightManager.night_started(wave) и выпускает
## COUNT_BASE + wave * COUNT_PER_WAVE зомби по Timer. Враги появляются за
## границей экрана — по кругу радиусом SPAWN_RADIUS вокруг центра лагеря.
## Состав волны: walker (база) + runner с 3-й ночи + spitter с 4-й ночи +
## brute каждую 5-ю ночь. На дне спавн прекращается.

const CAMPFIRE_GROUP: String = "campfire"
## Группа спавнера — по ней HUD находит источник сигнала boss_spawned.
const WAVE_SPAWNER_GROUP: String = "wave_spawner"
## Сигнал о спавне босса-громилы (brute): HUD показывает красную плашку.
signal boss_spawned
## Сигнал о спавне Некроманта (necromancer, с 10-й ночи): HUD показывает фиолетовую плашку.
signal necromancer_spawned

## Радиус круга спавна от центра лагеря, px (за пределами экрана).
const SPAWN_RADIUS: float = 650.0
## Интервал между спавнами внутри волны, сек.
const SPAWN_INTERVAL: float = 0.6
## Базовое количество врагов в волне.
const COUNT_BASE: int = 5
## Прибавка врагов за каждую ночь (базовая, до множителя агрессивности).
const COUNT_PER_WAVE: float = 4.0
## Баланс (Пакет 4): +15% к прибавке численности за каждую следующую волну,
## чтобы давление на базу росло агрессивнее (4.0 -> 4.6 зомби за волну).
const COUNT_GROWTH_MULTIPLIER: float = 1.15
## Доли runner/spitter от общего числа (fraktions).
const RUNNER_RATIO: float = 0.25
const SPITTER_RATIO: float = 0.15
## Новые типы (Пакет 4): зомби-горожанка (быстрая, со 2-й волны) и
## зомби-оборотень (крепкий, с рывком вблизи, с 4-й волны). Доли — от общего числа.
const GIRL_UNLOCK_WAVE: int = 2
const WEREWOLF_UNLOCK_WAVE: int = 4
const GIRL_RATIO: float = 0.2
const WEREWOLF_RATIO: float = 0.15
## «Кислотный дождь» (ночной модификатор): множитель числа плевунов в волне.
const ACID_RAIN_SPITTER_MULTIPLIER: float = 2.5
## Ночи, с которых открываются типы.
const RUNNER_UNLOCK_WAVE: int = 3
const SPITTER_UNLOCK_WAVE: int = 4
## Brute появляется каждую N-ю ночь.
const BRUTE_EVERY_NIGHTS: int = 5
## С этой ночи Громилу на «боссовых» волнах сменяет Некромант.
const NECROMANCER_UNLOCK_WAVE: int = 10
## Шанс, что в волне появится золотой носильщик (golden), 0..1.
const GOLDEN_CHANCE: float = 0.35

## Сцена зомби (Zombie.tscn).
@export var zombie_scene: PackedScene = null

var _spawn_queue: Array[String] = []
var _spawn_timer: Timer = null
var _spawn_center: Vector2 = Vector2.ZERO
var _wave: int = 1


func _ready() -> void:
	add_to_group(WAVE_SPAWNER_GROUP)
	_spawn_timer = _setup_spawn_timer()
	if not DayNightManager.night_started.is_connected(_on_night_started):
		DayNightManager.night_started.connect(_on_night_started)
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)


## Ночь началась — строим волну и запускаем спавн.
func _on_night_started(wave: int) -> void:
	_wave = maxi(wave, 1)
	_build_wave(_wave)
	if _spawn_queue.is_empty():
		# Очередь пуста — волна уже «заспавнена», DayNightManager может её засчитать.
		DayNightManager.notify_wave_spawns_done()
		return
	_spawn_center = _resolve_center()
	if _spawn_timer != null:
		_spawn_timer.start()


## День начался — прекращаем спавн и чистим нереализованную очередь.
func _on_day_started(_day: int) -> void:
	_spawn_queue.clear()
	if _spawn_timer != null:
		_spawn_timer.stop()


## Формирует состав волны: total = 5 + wave * 4.6 (рост численности +15% за волну)
## с добавлением новых типов (girl со 2-й ночи, werewolf с 4-й).
func _build_wave(wave: int) -> void:
	_spawn_queue.clear()
	var total: int = COUNT_BASE + int(round(float(wave) * COUNT_PER_WAVE * COUNT_GROWTH_MULTIPLIER))
	var runner_count: int = 0
	var spitter_count: int = 0
	var girl_count: int = 0
	var werewolf_count: int = 0
	# «Кислотный дождь»: плевунов заметно больше и они появляются уже с 3-й ночи.
	var acid_rain: bool = DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_ACID_RAIN)
	if wave >= GIRL_UNLOCK_WAVE:
		girl_count = int(floor(float(total) * GIRL_RATIO))
	if wave >= RUNNER_UNLOCK_WAVE:
		runner_count = int(floor(float(total) * RUNNER_RATIO))
	if wave >= WEREWOLF_UNLOCK_WAVE:
		werewolf_count = int(floor(float(total) * WEREWOLF_RATIO))
	if wave >= SPITTER_UNLOCK_WAVE or acid_rain:
		var spitter_mult: float = ACID_RAIN_SPITTER_MULTIPLIER if acid_rain else 1.0
		spitter_count = int(floor(float(total) * SPITTER_RATIO * spitter_mult))
	var brute_count: int = 1 if wave % BRUTE_EVERY_NIGHTS == 0 else 0
	# С 10-й ночи на «боссовых» волнах Громилу сменяет Некромант.
	var necromancer_count: int = 0
	if brute_count > 0 and wave >= NECROMANCER_UNLOCK_WAVE:
		brute_count = 0
		necromancer_count = 1
	var walker_count: int = maxi(
		total - runner_count - spitter_count - girl_count - werewolf_count - brute_count - necromancer_count, 0)
	for _i in walker_count:
		_spawn_queue.append("walker")
	for _i in girl_count:
		_spawn_queue.append("girl")
	for _i in runner_count:
		_spawn_queue.append("runner")
	for _i in werewolf_count:
		_spawn_queue.append("werewolf")
	for _i in spitter_count:
		_spawn_queue.append("spitter")
	for _i in brute_count:
		_spawn_queue.append("brute")
	for _i in necromancer_count:
		_spawn_queue.append("necromancer")
	# Золотой носильщик: 35% шанс на волну, бежит через карту мимо лагеря.
	if randf() < GOLDEN_CHANCE:
		_spawn_queue.append("golden")
	_spawn_queue.shuffle()


## Один тик спавна: достаём тип из очереди и создаём зомби.
## Когда очередь пустеет, сообщаем DayNightManager, что все зомби волны
## заспавнены — после их гибели ночь сразу сменится днём (досрочный рассвет).
func _on_spawn_tick() -> void:
	if _spawn_queue.is_empty():
		if _spawn_timer != null:
			_spawn_timer.stop()
		DayNightManager.notify_wave_spawns_done()
		return
	var type: String = _spawn_queue.pop_front()
	_spawn_zombie(type)
	if _spawn_queue.is_empty():
		if _spawn_timer != null:
			_spawn_timer.stop()
		DayNightManager.notify_wave_spawns_done()


func _spawn_zombie(type: String) -> void:
	if zombie_scene == null:
		push_warning("WaveSpawner: zombie_scene не назначена.")
		return
	var instance: Node = zombie_scene.instantiate()
	# Настраиваем тип и волну ДО добавления в дерево: _ready() применит статистику.
	if instance is Zombie:
		(instance as Zombie).configure(type, _wave)
	else:
		push_warning("WaveSpawner: zombie_scene не является Zombie.")
	_spawn_container().add_child(instance)
	if instance is Node2D:
		(instance as Node2D).global_position = _random_spawn_position()
	# Рычание при спавне (общий кулдаун 2.5 с в Zombie, чтобы не спамило).
	if instance is Zombie:
		(instance as Zombie).play_spawn_groan()
	# Босс-громила появился на поле — предупреждаем игрока (HUD показывает плашку).
	if type == "brute":
		boss_spawned.emit()
	# Некромант появился на поле — HUD показывает фиолетовую плашку.
	if type == "necromancer":
		necromancer_spawned.emit()


## Призыв Некроманта: создаёт зомби типа type волны wave в мировой точке world_pos.
## Возвращает созданного зомби или null, если сцена не назначена.
func spawn_summon(type: String, wave: int, world_pos: Vector2) -> Zombie:
	if zombie_scene == null:
		return null
	var instance: Node = zombie_scene.instantiate()
	if not (instance is Zombie):
		instance.queue_free()
		push_warning("WaveSpawner: zombie_scene не является Zombie.")
		return null
	(instance as Zombie).configure(type, wave)
	_spawn_container().add_child(instance)
	var zombie: Zombie = instance as Zombie
	zombie.global_position = world_pos
	zombie.play_spawn_groan()
	return zombie


## Точка на окружности радиусом SPAWN_RADIUS вокруг центра лагеря.
func _random_spawn_position() -> Vector2:
	var angle: float = randf() * TAU
	return _spawn_center + Vector2(cos(angle), sin(angle)) * SPAWN_RADIUS


## Центр круга спавна — позиция костра, иначе позиция самого спавнера.
func _resolve_center() -> Vector2:
	var node: Node = get_tree().get_first_node_in_group(CAMPFIRE_GROUP)
	if node is Node2D:
		return (node as Node2D).global_position
	return global_position


## Куда добавлять зомби: в родителя спавнера (общий слой уровня).
func _spawn_container() -> Node:
	var parent: Node = get_parent()
	return parent if parent != null else self


## Возвращает Timer спавна с именем "SpawnTimer" (берёт существующий или создаёт).
func _setup_spawn_timer() -> Timer:
	var timer: Timer = get_node_or_null("SpawnTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "SpawnTimer"
		add_child(timer)
	timer.wait_time = SPAWN_INTERVAL
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_spawn_tick):
		timer.timeout.connect(_on_spawn_tick)
	return timer
