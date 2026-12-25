extends Node
## DayNightManager — глобальный менеджер цикла дня и ночи ("Последний Костер").
##
## Полный цикл = 105 секунд: DAY (60с) -> DUSK (10с) -> NIGHT (35с).
## Ведёт current_phase / time_left / current_wave и рассылает сигналы фаз,
## чтобы HUD и системы врагов реагировали на смену времени суток.
##
## Пауза дерева: узел работает в режиме PROCESS_MODE_PAUSABLE, поэтому при
## get_tree().paused = true отсчёт delta прекращается и цикл замирает — это
## корректно для рекламных пауз и сворачивания вкладки (Яндекс.Игры).
##
## Регистрация: Project Settings -> Globals -> Autoload -> "DayNightManager"
## (путь res://scripts/DayNightManager.gd). Файл-автолоад намеренно без class_name.

## Длительности фаз цикла, сек (сумма = 105.0).
const DAY_DURATION: float = 60.0
const DUSK_DURATION: float = 10.0
const NIGHT_DURATION: float = 35.0
const CYCLE_DURATION: float = DAY_DURATION + DUSK_DURATION + NIGHT_DURATION

## Группа врагов (Zombie добавляется в неё в _ready). Пока в группе есть живые
## враги, ночная фаза не завершается, даже если таймер ночи дошёл до нуля.
const ENEMIES_GROUP: String = "enemies"
## Короткая пауза перед рассветом после зачистки волны, сек.
const WAVE_CLEARED_DELAY: float = 1.0

## Бонус «Идеальная оборона»: если за ночь Костёр не получил ни единицы урона,
## на рассвете игрок получает PERFECT_DEFENSE_GEAR_REWARD шестерёнок.
const PERFECT_DEFENSE_GEAR_REWARD: int = 10

## Строковые имена фаз (используются в HUD через signal time_updated).
const PHASE_DAY_NAME: String = "DAY"
const PHASE_DUSK_NAME: String = "DUSK"
const PHASE_NIGHT_NAME: String = "NIGHT"

## Ночные модификаторы (случайное событие с 3-й ночи).
const NIGHT_MODIFIER_NONE: String = ""
const NIGHT_MODIFIER_FOG: String = "fog"
const NIGHT_MODIFIER_BLOOD_MOON: String = "blood_moon"
const NIGHT_MODIFIER_ACID_RAIN: String = "acid_rain"
## Номер волны, с которой начинают выпадать ночные модификаторы.
const NIGHT_MODIFIER_MIN_WAVE: int = 3
## Шанс появления ночного модификатора за ночь (с 3-й волны): 45%.
const NIGHT_MODIFIER_CHANCE: float = 0.45
## Все возможные ночные модификаторы (из них случайно выбирается один на ночь).
const NIGHT_MODIFIER_IDS: Array[String] = [
	NIGHT_MODIFIER_FOG,
	NIGHT_MODIFIER_BLOOD_MOON,
	NIGHT_MODIFIER_ACID_RAIN,
]
## Тексты для плашки-предупреждения о ночном модификаторе (HUD читает по id).
const NIGHT_MODIFIER_INFO: Dictionary = {
	NIGHT_MODIFIER_FOG: {
		"title": "ГУСТОЙ ТУМАН",
		"desc": "Свет Костра -30%, но с зомби падает ×2 шестерёнок",
	},
	NIGHT_MODIFIER_BLOOD_MOON: {
		"title": "КРОВАВАЯ ЛУНА",
		"desc": "Зомби быстрее на +20%, но взрываются при смерти",
	},
	NIGHT_MODIFIER_ACID_RAIN: {
		"title": "КИСЛОТНЫЙ ДОЖДЬ",
		"desc": "Больше плевунов, но ElectricTrap бьёт в 1.5 раза чаще",
	},
}

## --- Погодные эффекты (Пакет 4) ---------------------------------------------
## Случайная погода при смене суток (шанс WEATHER_CHANCE = 40%):
##  • ночью (NIGHT)  — «Ночной дождь»: косые полупрозрачные капли + синее затемнение;
##  • днём (DAY)     — «Утренний туман»: мягкие плывущие слои тумана по краям экрана.
## DUSK всегда без погоды. Отрисовку выполняет GameHUD (CanvasLayer поверх мира).
const WEATHER_NONE: String = ""
const WEATHER_NIGHT_RAIN: String = "night_rain"
const WEATHER_MORNING_FOG: String = "morning_fog"
## Шанс, что при смене суток включится погода (0..1).
const WEATHER_CHANCE: float = 0.4
## Тексты для возможных плашек/подсказок HUD (по id погоды).
const WEATHER_INFO: Dictionary = {
	WEATHER_NIGHT_RAIN: {"title": "НОЧНОЙ ДОЖДЬ"},
	WEATHER_MORNING_FOG: {"title": "УТРЕННИЙ ТУМАН"},
}

## --- Пакет 5: живая карта (ресурсы, заброшенные постройки) -------------------
## Процедурный разброс ресурсов и руины с лутом/охраной на окраинах карты.
## Всё спавнится из кода (сцены инстансятся через load()), .tscn не меняются.
const CAMPFIRE_GROUP: String = "campfire"
const BUILD_ZONE_GROUP: String = "build_zone"
const LOOT_CRATE_GROUP: String = "loot_crate"
## Слой 4 = Enemies => битовое значение 8 (охранники руин уязвимы для пуль/гранат).
const ZOMBIE_ENEMIES_LAYER_BIT: int = 8
## Пути к сценам, которые инстансятся программно.
const RESOURCE_SCENE_PATH: String = "res://scenes/ResourceNode.tscn"
const LOOT_CRATE_SCENE_PATH: String = "res://scenes/LootCrate.tscn"
const ZOMBIE_SCENE_PATH: String = "res://scenes/Zombie.tscn"

## Ресурсы у базы: 1–2 «базовых» узла в кольце 235..300 px от Костра.
const BASE_RESOURCE_COUNT_MIN: int = 1
const BASE_RESOURCE_COUNT_MAX: int = 2
const BASE_RESOURCE_RADIUS_MIN: float = 235.0
const BASE_RESOURCE_RADIUS_MAX: float = 300.0
## Дальние ресурсы: 6–8 узлов в кольце 360..950 px от Костра.
const FAR_RESOURCE_COUNT_MIN: int = 6
const FAR_RESOURCE_COUNT_MAX: int = 8
const FAR_RESOURCE_RADIUS_MIN: float = 360.0
const FAR_RESOURCE_RADIUS_MAX: float = 950.0
## Минимальные зазоры при расстановке ресурсов, px.
const RESOURCE_SPACING: float = 85.0
const RESOURCE_BUILD_ZONE_CLEARANCE: float = 90.0
const RESOURCE_RUIN_CLEARANCE: float = 140.0
const RESOURCE_CRATE_CLEARANCE: float = 110.0
const RESOURCE_PLACE_ATTEMPTS: int = 48
## Свежие ресурсы на рассвете: шанс 50%, 1–2 штуки на окраинах (700..950 px).
const DAY_RESOURCE_CHANCE: float = 0.5
const DAY_RESOURCE_SPAWN_MIN: int = 1
const DAY_RESOURCE_SPAWN_MAX: int = 2
const DAY_RESOURCE_RADIUS_MIN: float = 700.0
const DAY_RESOURCE_RADIUS_MAX: float = 950.0
## Заброшенные постройки (руины): 2–3 штуки на 650..980 px от Костра.
const RUIN_COUNT_MIN: int = 2
const RUIN_COUNT_MAX: int = 3
const RUIN_RADIUS_MIN: float = 650.0
const RUIN_RADIUS_MAX: float = 980.0
const RUIN_MIN_SEPARATION: float = 240.0
const RUIN_BUILD_ZONE_CLEARANCE: float = 200.0
const RUIN_CRATE_CLEARANCE: float = 150.0
const RUIN_ANGLE_JITTER_RAD: float = 0.35
## Охрана руины: 2–3 зомби-охранника вокруг ящика (режим guard, как у дневных событий).
const RUIN_GUARD_COUNT_MIN: int = 2
const RUIN_GUARD_COUNT_MAX: int = 3
const RUIN_GUARD_OFFSET_MIN: float = 42.0
const RUIN_GUARD_OFFSET_MAX: float = 86.0
const RUIN_GUARD_TYPE: String = "walker"
## Шанс, что утром в пустой руине снова появится ящик с лутом и охраной.
const RUIN_CRATE_RESPAWN_CHANCE: float = 0.35
## Отступ от невидимых стен арены (Player.ARENA_MIN / Player.ARENA_MAX), px:
## руины, ящики с лутом и ресурсы спавнятся ТОЛЬКО внутри арены с этим запасом,
## чтобы ни один объект не оказался за границей доступной зоны.
const ARENA_SPAWN_MARGIN: float = 110.0

## Фазы суток.
enum Phase { DAY, DUSK, NIGHT }

## Начинается день (подготовка/сбор). Аргумент — номер волны ночи, к которой идём.
signal day_started(wave: int)
## Начались сумерки — предупреждение перед атакой.
signal dusk_started(wave: int)
## Началась ночь — пришла волна зомби с номером wave.
signal night_started(wave: int)
## Регулярное обновление таймера для HUD (раз в кадр).
signal time_updated(time_left: float, phase: String)
## Волна зачищена: все зомби текущей волны выпущены и уничтожены (HUD показывает
## всплывающий текст «Волна зачищена!»), через WAVE_CLEARED_DELAY начнётся DAY.
signal wave_cleared(wave: int)
## «Идеальная оборона»: ночь (wave) пережита без единого урона по Костру.
## Шестерёнки уже начислены, HUD показывает золотую плашку.
signal perfect_defense(wave: int)
## Погода сменилась (weather — id из WEATHER_*; "" — без погоды).
signal weather_changed(weather: String)

## Текущая фаза суток.
var current_phase: Phase = Phase.DAY
## Сколько секунд осталось до конца текущей фазы.
var time_left: float = DAY_DURATION
## Номер текущего цикла/волны, начинается с 1.
var current_wave: int = 1

var _announced: bool = false
## Все зомби текущей волны уже заспавнены (сообщает WaveSpawner).
var _wave_spawns_done: bool = false
## Волна уже засчитана зачищенной (защита от повторного запуска рассвета).
var _wave_cleared: bool = false
## Остаток паузы перед рассветом после зачистки (-1.0 — пауза не идёт).
var _dawn_delay_left: float = -1.0
## Активный ночной модификатор текущей ночи ("" — нет модификатора).
var active_night_modifier: String = NIGHT_MODIFIER_NONE
## Активная погода текущей фазы ("" — без погоды).
var active_weather: String = WEATHER_NONE
## Идёт ночная фаза (для учёта урона по Костру в рамках одной ночи).
var _night_active: bool = false
## Костёр получил хотя бы единицу урона в текущую ночь.
var _campfire_damaged_this_night: bool = false

## --- Пакет 5: состояние живой карты -----------------------------------------
## Мир забега уже размечен (руины + процедурный разброс ресурсов).
var _world_initialized: bool = false
## Все узлы, заспавненные нами (убираются при reset_cycle).
var _spawned_nodes: Array[Node] = []
## Записи руин: {"building": AbandonedBuilding, "crate": Node2D|null, "guards": Array}.
var _ruins: Array[Dictionary] = []
## Охранники руин текущего дня (на ночь убираются, чтобы не мешать волне).
var _ruin_guards: Array[Zombie] = []
## Занятые позиции уже расставленных ресурсов (проверка зазоров).
var _reserved_points: Array[Vector2] = []


func _ready() -> void:
	# Замираем вместе с деревом (пауза рекламы / сворачивание вкладки).
	process_mode = Node.PROCESS_MODE_PAUSABLE
	current_phase = Phase.DAY
	time_left = DAY_DURATION
	current_wave = 1
	active_night_modifier = NIGHT_MODIFIER_NONE
	_roll_weather(current_phase)
	_reset_wave_clear_state()


func _process(delta: float) -> void:
	# Первый day_started отправляем в первом же кадре процесса: к этому моменту
	# _ready() главной сцены уже отработал и её слушатели подключены к сигналам.
	if not _announced:
		_announced = true
		_emit_phase_started(current_phase)
	_advance_time(delta)


## Полный сброс цикла к первому дню первой волны (новый забег).
func reset_cycle() -> void:
	current_phase = Phase.DAY
	time_left = DAY_DURATION
	current_wave = 1
	_announced = false
	active_night_modifier = NIGHT_MODIFIER_NONE
	_roll_weather(Phase.DAY)
	_night_active = false
	_campfire_damaged_this_night = false
	_reset_wave_clear_state()
	# Пакет 5: новый забег — убираем прежние руины/ресурсы и размечаем карту заново.
	_reset_world_state()


## Вызывает WaveSpawner, когда все зомби текущей волны уже выпущены на поле.
## После этого, как только группа "enemies" опустеет, ночь сразу сменится днём.
func notify_wave_spawns_done() -> void:
	if current_phase == Phase.NIGHT:
		_wave_spawns_done = true


## Сбрасывает состояние «волна зачищена» (новая фаза / новый цикл).
func _reset_wave_clear_state() -> void:
	_wave_spawns_done = false
	_wave_cleared = false
	_dawn_delay_left = -1.0


## Пропускает текущую фазу и сразу начинает ночь текущей волны (для отладки/скипа).
## Возвращает true, если переход состоялся из фазы DAY (досрочный старт волны),
## false — если ночь уже идёт или старт был из DUSK.
func skip_to_night() -> bool:
	if current_phase == Phase.NIGHT:
		return false
	var was_day: bool = current_phase == Phase.DAY
	_enter_phase(Phase.NIGHT)
	return was_day


## Строковое имя текущей фазы ("DAY" / "DUSK" / "NIGHT").
func get_phase_name() -> String:
	match current_phase:
		Phase.DAY:
			return PHASE_DAY_NAME
		Phase.DUSK:
			return PHASE_DUSK_NAME
		Phase.NIGHT:
			return PHASE_NIGHT_NAME
	return PHASE_DAY_NAME


## Продвигает таймер и при необходимости переключает фазы (учёт «перебора» delta).
## Ночная фаза не завершается, пока на карте остаются живые враги: таймер
## держится на нуле, а переход на DAY происходит только после их гибели.
## Если все зомби волны уже заспавнены и уничтожены — не ждём конца таймера
## ночи, а сразу запускаем короткую паузу WAVE_CLEARED_DELAY и рассвет (DAY).
func _advance_time(delta: float) -> void:
	if current_phase == Phase.NIGHT:
		if _dawn_delay_left >= 0.0:
			# Идёт короткая пауза после зачистки волны: таймер ночи держим на нуле.
			_dawn_delay_left -= delta
			if _dawn_delay_left <= 0.0:
				_dawn_delay_left = -1.0
				# _enter_wave_cleared_day() выставляет фазу DAY с полным таймером
				# DAY_DURATION (60с). Возвращаемся сразу, чтобы НЕ затереть новый
				# таймер дня нулём (иначе сумерки наступали бы мгновенно).
				_enter_wave_cleared_day()
				time_updated.emit(time_left, get_phase_name())
				return
			time_left = 0.0
			time_updated.emit(time_left, get_phase_name())
			return
		if _can_start_dawn_delay():
			_dawn_delay_left = WAVE_CLEARED_DELAY
			time_left = 0.0
			wave_cleared.emit(current_wave)
			time_updated.emit(time_left, get_phase_name())
			return
	time_left -= delta
	while time_left <= 0.0:
		# Ночь «зависает» на нуле, пока есть живые враги (группа "enemies").
		if current_phase == Phase.NIGHT and _has_living_enemies():
			time_left = 0.0
			break
		var overflow: float = -time_left
		_enter_next_phase()
		time_left -= overflow
	time_updated.emit(time_left, get_phase_name())


## Можно ли запустить досрочный рассвет: идёт ночь, все зомби волны уже
## заспавнены, на карте нет живых врагов, волна ещё не засчитана зачищенной.
func _can_start_dawn_delay() -> bool:
	if current_phase != Phase.NIGHT:
		return false
	if _wave_cleared or not _wave_spawns_done:
		return false
	return not _has_living_enemies()


## Досрочный рассвет после зачистки волны: номер волны растёт, включается DAY
## с полным таймером дня (DAY_DURATION = 60 сек), чтобы после плашки «Волна
## зачищена!» игрок получил полноценный день, а не мгновенные сумерки.
func _enter_wave_cleared_day() -> void:
	_wave_cleared = true
	_finish_night_perfect_check()
	current_wave += 1
	_enter_phase(Phase.DAY)
	time_left = DAY_DURATION


## true, если на сцене есть хотя бы один живой враг (группа "enemies").
## Мёртвые зомби игнорируются, даже если queue_free ещё не отработал.
func _has_living_enemies() -> bool:
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		return true
	return false


## Переход к следующей фазе цикла; после NIGHT начинается новая волна и день.
func _enter_next_phase() -> void:
	match current_phase:
		Phase.DAY:
			_enter_phase(Phase.DUSK)
		Phase.DUSK:
			_enter_phase(Phase.NIGHT)
		Phase.NIGHT:
			_finish_night_perfect_check()
			current_wave += 1
			_enter_phase(Phase.DAY)


## Устанавливает фазу, выставляет её длительность и рассылает сигнал старта.
## Перед сигналом NIGHT выбирает ночной модификатор (с 3-й волны), чтобы
## слушатели night_started (HUD, спавнер, ловушки, зомби) видели его сразу.
func _enter_phase(phase: Phase) -> void:
	current_phase = phase
	time_left = _phase_duration(phase)
	_reset_wave_clear_state()
	if phase == Phase.NIGHT:
		# Ночь началась: обнуляем счётчик урона по Костру для бонуса «Идеальная оборона».
		_night_active = true
		_campfire_damaged_this_night = false
		_roll_night_modifier()
	else:
		_night_active = false
		active_night_modifier = NIGHT_MODIFIER_NONE
	# Погода выбирается ДО сигнала фазы, чтобы HUD/спавнер сразу видели active_weather.
	_roll_weather(phase)
	_emit_phase_started(phase)


## Костёр получил урон (вызывает Campfire.take_damage): ночь больше не «идеальная».
func notify_campfire_damaged() -> void:
	if _night_active:
		_campfire_damaged_this_night = true


## Рассвет после ночи: если Костёр не получил ни единицы урона — начисляем
## +PERFECT_DEFENSE_GEAR_REWARD шестерёнок и сообщаем HUD сигналом perfect_defense.
func _finish_night_perfect_check() -> void:
	if not _night_active:
		return
	_night_active = false
	if _campfire_damaged_this_night:
		return
	GameManager.add_resource(GameManager.RES_GEARS, PERFECT_DEFENSE_GEAR_REWARD)
	perfect_defense.emit(current_wave)


## Случайно выбирает ночной модификатор для текущей волны (с 3-й ночи).
## Модификатор выпадает не каждую ночь, а с шансом 45% — как неожиданный сюрприз.
func _roll_night_modifier() -> void:
	if current_wave < NIGHT_MODIFIER_MIN_WAVE or randf() >= NIGHT_MODIFIER_CHANCE:
		active_night_modifier = NIGHT_MODIFIER_NONE
		return
	active_night_modifier = NIGHT_MODIFIER_IDS.pick_random()


## Активный ночной модификатор текущей ночи ("" — без модификатора).
func get_night_modifier() -> String:
	return active_night_modifier


## true, если сейчас активен указанный ночной модификатор.
func has_night_modifier(modifier_id: String) -> bool:
	return active_night_modifier == modifier_id and not modifier_id.is_empty()


## Тексты плашки модификатора (title/desc) или пустой словарь для неизвестного id.
func get_night_modifier_info(modifier_id: String) -> Dictionary:
	if NIGHT_MODIFIER_INFO.has(modifier_id):
		return NIGHT_MODIFIER_INFO[modifier_id] as Dictionary
	return {}


# --- Погода (Пакет 4) -------------------------------------------------------

## Случайно выбирает погоду для новой фазы (шанс WEATHER_CHANCE = 40%):
## ночью — «Ночной дождь», днём — «Утренний туман», в сумерках — без погоды.
## Рассылает weather_changed(active_weather) слушателям (GameHUD).
func _roll_weather(phase: Phase) -> void:
	var weather: String = WEATHER_NONE
	if randf() < WEATHER_CHANCE:
		match phase:
			Phase.NIGHT:
				weather = WEATHER_NIGHT_RAIN
			Phase.DAY:
				weather = WEATHER_MORNING_FOG
			_:
				weather = WEATHER_NONE
	active_weather = weather
	weather_changed.emit(active_weather)


## Активная погода текущей фазы (id из WEATHER_*; "" — без погоды).
func get_weather() -> String:
	return active_weather


## true, если сейчас активна указанная погода.
func has_weather(weather_id: String) -> bool:
	return active_weather == weather_id and not weather_id.is_empty()


func _phase_duration(phase: Phase) -> float:
	match phase:
		Phase.DAY:
			return DAY_DURATION
		Phase.DUSK:
			return DUSK_DURATION
		Phase.NIGHT:
			return NIGHT_DURATION
	return DAY_DURATION


func _emit_phase_started(phase: Phase) -> void:
	match phase:
		Phase.DAY:
			# Сначала слушатели (DayEventSpawner ставит свой ящик/выжившего),
			# затем живая карта: руины/ресурсы учитывают уже занятые точки.
			day_started.emit(current_wave)
			_handle_day_world_update()
		Phase.DUSK:
			dusk_started.emit(current_wave)
		Phase.NIGHT:
			# Ночью охрана руин убирается, чтобы не блокировать зачистку волны.
			_clear_ruin_guards()
			night_started.emit(current_wave)


# --- Пакет 5: живая карта (ресурсы, руины) ----------------------------------

## Сбрасывает состояние живой карты (новый забег): убирает заспавненные нами
## узлы (руины, ящики, охранников, доп. ресурсы) и обнуляет списки.
func _reset_world_state() -> void:
	for node in _spawned_nodes:
		if is_instance_valid(node):
			if node is Zombie:
				(node as Zombie).remove_from_group(ENEMIES_GROUP)
			node.queue_free()
	_spawned_nodes.clear()
	_ruin_guards.clear()
	_ruins.clear()
	_reserved_points.clear()
	_world_initialized = false


## Обновление мира при старте нового дня:
##  • первый день забега — размещаем руины и делаем процедурный разброс ресурсов;
##  • каждый следующий рассвет — 50% шанс 1–2 свежих ресурсов на окраинах и
##    35% шанс нового ящика в пустой руине.
func _handle_day_world_update() -> void:
	if not _world_initialized:
		_world_initialized = true
		_setup_run_world()
		return
	_spawn_dawn_resources()
	_refresh_ruins_on_dawn()


## Разметка мира на старте забега: сначала руины (с ящиками и охраной),
## затем процедурный разброс ресурсов с учётом занятых руинами точек.
func _setup_run_world() -> void:
	var center_node: Node2D = _get_campfire_node()
	if center_node == null:
		return
	var parent: Node = center_node.get_parent()
	if parent == null:
		return
	var center: Vector2 = center_node.global_position
	_reserved_points.clear()
	_spawn_ruins(center, parent)
	_scatter_resources(center, parent)


## --- Заброшенные постройки (руины) ------------------------------------------

## Спавнит 2–3 руины в разных сторонах карты (кольцо 650..980 px от Костра),
## в каждой — ящик с лутом и 2–3 зомби-охранника рядом.
func _spawn_ruins(center: Vector2, parent: Node) -> void:
	var count: int = randi_range(RUIN_COUNT_MIN, RUIN_COUNT_MAX)
	var base_angle: float = randf() * TAU
	var crate_scene: PackedScene = load(LOOT_CRATE_SCENE_PATH) as PackedScene
	for i in count:
		# Равномерно разносим руины по сторонам света + небольшой случайный разброс.
		var angle: float = base_angle + TAU * float(i) / float(count) + randf_range(-RUIN_ANGLE_JITTER_RAD, RUIN_ANGLE_JITTER_RAD)
		var building_pos: Vector2 = _pick_ruin_position(center, angle)
		var building: AbandonedBuilding = AbandonedBuilding.new()
		building.setup(i % AbandonedBuilding.VARIANT_COUNT, randi())
		building.name = "AbandonedBuilding%d" % (i + 1)
		parent.add_child(building)
		building.global_position = building_pos
		_spawned_nodes.append(building)
		var record: Dictionary = {"building": building, "crate": null, "guards": []}
		_ruins.append(record)
		_spawn_ruin_crate(record, parent, crate_scene)


## Подбирает позицию руины на луче angle (кольцо 650..980 px) с проверкой зазоров
## от других руин, слотов застройки, ящиков и уже расставленных ресурсов.
## Точка всегда зажимается внутрь арены с отступом ARENA_SPAWN_MARGIN от стен.
func _pick_ruin_position(center: Vector2, angle: float) -> Vector2:
	var best: Vector2 = _clamp_ruin_to_arena(center + Vector2.RIGHT.rotated(angle) * randf_range(RUIN_RADIUS_MIN, RUIN_RADIUS_MAX))
	var best_gap: float = -INF
	for _attempt in RESOURCE_PLACE_ATTEMPTS:
		var a: float = angle + randf_range(-RUIN_ANGLE_JITTER_RAD, RUIN_ANGLE_JITTER_RAD)
		var candidate: Vector2 = _clamp_ruin_to_arena(center + Vector2.RIGHT.rotated(a) * randf_range(RUIN_RADIUS_MIN, RUIN_RADIUS_MAX))
		var gap: float = _ruin_free_gap(candidate)
		if gap >= 0.0:
			return candidate
		if gap > best_gap:
			best_gap = gap
			best = candidate
	return best


## Зажимает точку спавна внутрь доступной арены: x в [ARENA_MIN.x + отступ,
## ARENA_MAX.x - отступ], y аналогично. Границы берутся из Player.ARENA_MIN/MAX
## (те же, что ограничивают перемещение игрока), отступ — ARENA_SPAWN_MARGIN.
func _clamp_to_arena(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, Player.ARENA_MIN.x + ARENA_SPAWN_MARGIN, Player.ARENA_MAX.x - ARENA_SPAWN_MARGIN),
		clampf(pos.y, Player.ARENA_MIN.y + ARENA_SPAWN_MARGIN, Player.ARENA_MAX.y - ARENA_SPAWN_MARGIN))


## Клэмп позиции руины: как _clamp_to_arena, но с учётом смещения ящика с лутом
## (AbandonedBuilding.CRATE_ANCHOR), чтобы и сам ящик оставался внутри отступа
## ARENA_SPAWN_MARGIN от невидимых стен (а не на 4 px дальше, как было бы при
## клэмпе только по позиции постройки).
func _clamp_ruin_to_arena(pos: Vector2) -> Vector2:
	var anchor: Vector2 = AbandonedBuilding.CRATE_ANCHOR
	var min_pos: Vector2 = Vector2(
		Player.ARENA_MIN.x + ARENA_SPAWN_MARGIN - minf(anchor.x, 0.0),
		Player.ARENA_MIN.y + ARENA_SPAWN_MARGIN - minf(anchor.y, 0.0))
	var max_pos: Vector2 = Vector2(
		Player.ARENA_MAX.x - ARENA_SPAWN_MARGIN - maxf(anchor.x, 0.0),
		Player.ARENA_MAX.y - ARENA_SPAWN_MARGIN - maxf(anchor.y, 0.0))
	return Vector2(clampf(pos.x, min_pos.x, max_pos.x), clampf(pos.y, min_pos.y, max_pos.y))


## Минимальный «запас» позиции руины относительно занятых точек, px
## (>= 0 — позиция свободна; отрицательный — насколько перекрывается).
func _ruin_free_gap(pos: Vector2) -> float:
	var gap: float = INF
	for record in _ruins:
		var building_v: Variant = record.get("building")
		if is_instance_valid(building_v) and building_v is Node2D:
			gap = minf(gap, pos.distance_to((building_v as Node2D).global_position) - RUIN_MIN_SEPARATION)
	for zone_pos in _collect_build_zone_positions():
		gap = minf(gap, pos.distance_to(zone_pos) - RUIN_BUILD_ZONE_CLEARANCE)
	for crate_pos in _collect_crate_positions():
		gap = minf(gap, pos.distance_to(crate_pos) - RUIN_CRATE_CLEARANCE)
	for point in _reserved_points:
		gap = minf(gap, pos.distance_to(point) - RESOURCE_RUIN_CLEARANCE)
	return gap


## Спавнит ящик с лутом в руине (в центре фундамента) и охрану рядом с ним.
func _spawn_ruin_crate(record: Dictionary, parent: Node, crate_scene: PackedScene = null) -> void:
	var building_v: Variant = record.get("building")
	if not is_instance_valid(building_v) or not (building_v is AbandonedBuilding):
		return
	var building: AbandonedBuilding = building_v as AbandonedBuilding
	var scene: PackedScene = crate_scene
	if scene == null:
		scene = load(LOOT_CRATE_SCENE_PATH) as PackedScene
	if scene == null:
		return
	var crate_node: Node = scene.instantiate()
	if not crate_node is Node2D:
		if crate_node != null:
			crate_node.queue_free()
		return
	var crate: Node2D = crate_node as Node2D
	parent.add_child(crate)
	crate.name = "RuinLootCrate"
	crate.global_position = building.global_position + building.get_crate_anchor()
	record["crate"] = crate
	_spawned_nodes.append(crate)
	_spawn_ruin_guards(record, building, parent)


## Спавнит 2–3 зомби-охранника вокруг ящика руины (режим guard: стоят на посту,
## атакуют подошедшего игрока и мешают вскрыть ящик, пока живы).
func _spawn_ruin_guards(record: Dictionary, building: AbandonedBuilding, parent: Node) -> void:
	var zombie_scene: PackedScene = load(ZOMBIE_SCENE_PATH) as PackedScene
	if zombie_scene == null:
		return
	var crate_pos: Vector2 = building.global_position + building.get_crate_anchor()
	var guards: Array = []
	var count: int = randi_range(RUIN_GUARD_COUNT_MIN, RUIN_GUARD_COUNT_MAX)
	for _i in count:
		var z_node: Node = zombie_scene.instantiate()
		if not z_node is Zombie:
			if z_node != null:
				z_node.queue_free()
			break
		var zombie: Zombie = z_node as Zombie
		zombie.configure(RUIN_GUARD_TYPE, current_wave)
		parent.add_child(zombie)
		var offset: Vector2 = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(RUIN_GUARD_OFFSET_MIN, RUIN_GUARD_OFFSET_MAX)
		zombie.global_position = crate_pos + offset
		# Слой 4 (Enemies) + группа "enemies": уязвимы для пуль/гранат игрока.
		zombie.collision_layer = ZOMBIE_ENEMIES_LAYER_BIT
		zombie.set_guard_mode(zombie.global_position)
		if not zombie.is_in_group(ENEMIES_GROUP):
			zombie.add_to_group(ENEMIES_GROUP)
		guards.append(zombie)
		_ruin_guards.append(zombie)
		_spawned_nodes.append(zombie)
	record["guards"] = guards


## Убирает охрану руин (вызывается при наступлении ночи): снимаем с группы
## "enemies" сразу, чтобы подсчёт живых врагов не ждал queue_free.
func _clear_ruin_guards() -> void:
	for zombie in _ruin_guards:
		if is_instance_valid(zombie):
			zombie.remove_from_group(ENEMIES_GROUP)
			zombie.queue_free()
	_ruin_guards.clear()
	for record in _ruins:
		record["guards"] = []


## Утреннее обновление руин: в пустой руине (ящик уже вскрыт/удалён) с шансом
## 35% появляется новый ящик с лутом и свежая охрана.
func _refresh_ruins_on_dawn() -> void:
	if _ruins.is_empty():
		return
	var center_node: Node2D = _get_campfire_node()
	if center_node == null:
		return
	var parent: Node = center_node.get_parent()
	if parent == null:
		return
	var crate_scene: PackedScene = load(LOOT_CRATE_SCENE_PATH) as PackedScene
	for record in _ruins:
		if not is_instance_valid(record.get("building")):
			continue
		if _ruin_has_crate(record):
			continue
		if randf() >= RUIN_CRATE_RESPAWN_CHANCE:
			continue
		_spawn_ruin_crate(record, parent, crate_scene)


## true, если в руине ещё лежит невскрытый ящик (ссылка валидна и не удаляется).
func _ruin_has_crate(record: Dictionary) -> bool:
	var crate: Variant = record.get("crate")
	if crate == null:
		return false
	if not is_instance_valid(crate) or not (crate is Node):
		record["crate"] = null
		return false
	if (crate as Node).is_queued_for_deletion():
		record["crate"] = null
		return false
	return true


## --- Процедурный разброс ресурсов -------------------------------------------

## Старт забега: возле базы остаётся 1–2 базовых ресурса, остальные 6–8 деревьев
## и куч металлолома уезжают в случайные точки на 360..950 px от Костра.
## Существующие узлы из Main.tscn переставляются, недостающие — доспавниваются.
func _scatter_resources(center: Vector2, parent: Node) -> void:
	var existing: Array[ResourceNode] = _collect_resource_nodes()
	var pool: Array[ResourceNode] = existing.duplicate()
	pool.shuffle()
	var base_count: int = mini(randi_range(BASE_RESOURCE_COUNT_MIN, BASE_RESOURCE_COUNT_MAX), pool.size())
	var far_nodes: Array[ResourceNode] = []
	# 1) 1–2 базовых ресурса в кольце 235..300 px от Костра.
	for i in base_count:
		var node: ResourceNode = pool[i]
		var pos: Vector2 = _pick_resource_position(center, BASE_RESOURCE_RADIUS_MIN, BASE_RESOURCE_RADIUS_MAX)
		node.global_position = pos
		_reserved_points.append(pos)
	# 2) Остальные существующие узлы — на дальние позиции (360..950 px).
	var far_wood: int = 0
	var far_scrap: int = 0
	for i in range(base_count, pool.size()):
		var node: ResourceNode = pool[i]
		var pos: Vector2 = _pick_resource_position(center, FAR_RESOURCE_RADIUS_MIN, FAR_RESOURCE_RADIUS_MAX)
		node.global_position = pos
		_reserved_points.append(pos)
		far_nodes.append(node)
		if node.get_resource_type() == "scrap":
			far_scrap += 1
		else:
			far_wood += 1
	# 3) Доспавниваем новые узлы до 6–8 дальних (тип выбираем по балансу wood/scrap).
	var far_target: int = randi_range(FAR_RESOURCE_COUNT_MIN, FAR_RESOURCE_COUNT_MAX)
	var placed_far: int = far_nodes.size()
	while placed_far < far_target:
		var res_type: String = "wood" if far_wood <= far_scrap else "scrap"
		var new_node: ResourceNode = _spawn_resource_node(parent, res_type)
		if new_node == null:
			break
		var pos: Vector2 = _pick_resource_position(center, FAR_RESOURCE_RADIUS_MIN, FAR_RESOURCE_RADIUS_MAX)
		new_node.global_position = pos
		_reserved_points.append(pos)
		placed_far += 1
		if res_type == "scrap":
			far_scrap += 1
		else:
			far_wood += 1


## Инстансит новый ResourceNode из сцены, настраивает тип и кладёт в parent.
func _spawn_resource_node(parent: Node, res_type: String) -> ResourceNode:
	var scene: PackedScene = load(RESOURCE_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var instance: Node = scene.instantiate()
	if not instance is ResourceNode:
		if instance != null:
			instance.queue_free()
		return null
	var node: ResourceNode = instance as ResourceNode
	node.configure(res_type)
	node.name = "SpawnedScrapNode" if res_type == "scrap" else "SpawnedWoodNode"
	parent.add_child(node)
	_spawned_nodes.append(node)
	return node


## Случайная свободная точка в кольце r_min..r_max вокруг Костра: позиция
## принимается, только если выдержаны зазоры от базы, слотов, руин, ящиков и
## уже расставленных ресурсов; иначе берётся лучшая из попыток.
## Точка всегда зажимается внутрь арены с отступом ARENA_SPAWN_MARGIN от стен.
func _pick_resource_position(center: Vector2, r_min: float, r_max: float) -> Vector2:
	var best: Vector2 = _clamp_to_arena(center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(r_min, r_max))
	var best_gap: float = -INF
	for _attempt in RESOURCE_PLACE_ATTEMPTS:
		var candidate: Vector2 = _clamp_to_arena(center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(r_min, r_max))
		var gap: float = _resource_free_gap(candidate)
		if gap >= 0.0:
			return candidate
		if gap > best_gap:
			best_gap = gap
			best = candidate
	return best


## Минимальный «запас» позиции ресурса относительно занятых точек, px
## (>= 0 — позиция свободна; отрицательный — насколько перекрывается).
func _resource_free_gap(pos: Vector2) -> float:
	var gap: float = INF
	for zone_pos in _collect_build_zone_positions():
		gap = minf(gap, pos.distance_to(zone_pos) - RESOURCE_BUILD_ZONE_CLEARANCE)
	for record in _ruins:
		var building_v: Variant = record.get("building")
		if is_instance_valid(building_v) and building_v is Node2D:
			gap = minf(gap, pos.distance_to((building_v as Node2D).global_position) - RESOURCE_RUIN_CLEARANCE)
	for crate_pos in _collect_crate_positions():
		gap = minf(gap, pos.distance_to(crate_pos) - RESOURCE_CRATE_CLEARANCE)
	for point in _reserved_points:
		gap = minf(gap, pos.distance_to(point) - RESOURCE_SPACING)
	return gap


## Каждый новый рассвет: с шансом 50% на окраинах карты (700..950 px)
## появляются 1–2 свежих ресурса (дерево или металлолом).
func _spawn_dawn_resources() -> void:
	if randf() >= DAY_RESOURCE_CHANCE:
		return
	var center_node: Node2D = _get_campfire_node()
	if center_node == null:
		return
	var parent: Node = center_node.get_parent()
	if parent == null:
		return
	var center: Vector2 = center_node.global_position
	var count: int = randi_range(DAY_RESOURCE_SPAWN_MIN, DAY_RESOURCE_SPAWN_MAX)
	for _i in count:
		var res_type: String = "wood" if randf() < 0.5 else "scrap"
		var node: ResourceNode = _spawn_resource_node(parent, res_type)
		if node == null:
			return
		var pos: Vector2 = _pick_resource_position(center, DAY_RESOURCE_RADIUS_MIN, DAY_RESOURCE_RADIUS_MAX)
		node.global_position = pos
		_reserved_points.append(pos)


## --- Вспомогательные сборщики точек -----------------------------------------

## Все существующие на карте узлы ресурсов (по группам "wood_node" / "scrap_node").
func _collect_resource_nodes() -> Array[ResourceNode]:
	var nodes: Array[ResourceNode] = []
	for group_name: String in ["wood_node", "scrap_node"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if node is ResourceNode and not nodes.has(node):
				nodes.append(node as ResourceNode)
	return nodes


## Мировые позиции всех слотов постройки (группа "build_zone").
func _collect_build_zone_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(BUILD_ZONE_GROUP):
		if node is Node2D and is_instance_valid(node):
			positions.append((node as Node2D).global_position)
	return positions


## Мировые позиции всех активных ящиков с лутом (группа "loot_crate").
func _collect_crate_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(LOOT_CRATE_GROUP):
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		if (node as Node).is_queued_for_deletion():
			continue
		positions.append((node as Node2D).global_position)
	return positions


## Узел Костра (группа "campfire") или null, если сцена без Костра.
func _get_campfire_node() -> Node2D:
	var node: Node = get_tree().get_first_node_in_group(CAMPFIRE_GROUP)
	if node is Node2D and is_instance_valid(node):
		return node as Node2D
	return null
