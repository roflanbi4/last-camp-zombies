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

## Строковые имена фаз (используются в HUD через signal time_updated).
const PHASE_DAY_NAME: String = "DAY"
const PHASE_DUSK_NAME: String = "DUSK"
const PHASE_NIGHT_NAME: String = "NIGHT"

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


func _ready() -> void:
	# Замираем вместе с деревом (пауза рекламы / сворачивание вкладки).
	process_mode = Node.PROCESS_MODE_PAUSABLE
	current_phase = Phase.DAY
	time_left = DAY_DURATION
	current_wave = 1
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
	_reset_wave_clear_state()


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
				_enter_wave_cleared_day()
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


## Досрочный рассвет после зачистки волны: номер волны растёт, включается DAY.
func _enter_wave_cleared_day() -> void:
	_wave_cleared = true
	current_wave += 1
	_enter_phase(Phase.DAY)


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
			current_wave += 1
			_enter_phase(Phase.DAY)


## Устанавливает фазу, выставляет её длительность и рассылает сигнал старта.
func _enter_phase(phase: Phase) -> void:
	current_phase = phase
	time_left = _phase_duration(phase)
	_reset_wave_clear_state()
	_emit_phase_started(phase)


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
			day_started.emit(current_wave)
		Phase.DUSK:
			dusk_started.emit(current_wave)
		Phase.NIGHT:
			night_started.emit(current_wave)
