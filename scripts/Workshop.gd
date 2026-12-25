class_name Workshop
extends Node2D
## Мастерская: вспомогательная постройка лагеря.
##
## Подписывается на сигналы DayNightManager и в фазе DAY каждые REPAIR_INTERVAL
## секунд лечит все повреждённые объекты группы "barricade" на REPAIR_AMOUNT
## через heal(). Ночью (DUSK/NIGHT) ремонт останавливается.
## Работает по Timer (без _process и без шейдеров — щадящий режим для веба).

const BARRICADE_GROUP: String = "barricade"
const CAMPFIRE_GROUP: String = "campfire"
## Интервал ремонта, сек.
const REPAIR_INTERVAL: float = 2.0
## Сколько HP восстанавливает один тик ремонта (баррикады).
const REPAIR_AMOUNT: int = 15
## Сколько HP восстанавливает костру один тик ремонта в фазе DAY.
const CAMPFIRE_HEAL_AMOUNT: int = 10

## Визуал ремонта: пунктирная зелёная линия от мастерской к цели + летящая искра.
const REPAIR_BEAM_COLOR: Color = Color(0.35, 1.0, 0.5, 0.9)
const REPAIR_BEAM_SPARK_COLOR: Color = Color(0.75, 1.0, 0.75, 1.0)
const REPAIR_BEAM_WIDTH: float = 2.0
const REPAIR_BEAM_DASH_LENGTH: float = 7.0
const REPAIR_BEAM_DASH_GAP: float = 6.0
const REPAIR_BEAM_SPARK_SIZE: float = 4.0
const REPAIR_BEAM_FLIGHT_TIME: float = 0.35
const REPAIR_BEAM_FADE_TIME: float = 0.2
## Слой отрисовки луча ремонта: поверх построек, под HUD-элементами.
const REPAIR_BEAM_Z_INDEX: int = 6

## Множитель ремонта от уровней улучшения здания (по умолчанию 1.0).
var repair_multiplier: float = 1.0

var _repair_timer: Timer = null


func _ready() -> void:
	_disable_physics_collision()
	_repair_timer = _setup_repair_timer()
	_connect_phase_signals()
	# Если сцена уже загружена в фазе дня — начинаем ремонт сразу
	# (первый сигнал day_started придёт только в следующем цикле).
	if DayNightManager.get_phase_name() == "DAY":
		_start_repair()


## Мастерская не должна быть физическим препятствием: игрок обязан свободно
## заходить в зону её апгрейда (BuildZone). Корень Workshop.tscn — StaticBody2D,
## но скрипт типизирован как Node2D, поэтому проверяем свойства динамически
## ("collision_layer" in self): обнуляем collision_layer / collision_mask и
## отключаем CollisionShape2D (через set_deferred, чтобы не менять физику
## во время колбэка _ready).
func _disable_physics_collision() -> void:
	if "collision_layer" in self:
		set("collision_layer", 0)
	if "collision_mask" in self:
		set("collision_mask", 0)
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).set_deferred("disabled", true)


func _connect_phase_signals() -> void:
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)
	if not DayNightManager.dusk_started.is_connected(_on_phase_ended):
		DayNightManager.dusk_started.connect(_on_phase_ended)
	if not DayNightManager.night_started.is_connected(_on_phase_ended):
		DayNightManager.night_started.connect(_on_phase_ended)


func _on_day_started(_wave: int) -> void:
	_start_repair()


func _on_phase_ended(_wave: int) -> void:
	_stop_repair()


func _start_repair() -> void:
	if _repair_timer != null and _repair_timer.is_stopped():
		_repair_timer.start()


func _stop_repair() -> void:
	if _repair_timer != null and not _repair_timer.is_stopped():
		_repair_timer.stop()


## Один тик ремонта: лечим все повреждённые баррикады в группе и, в фазе DAY,
## подлечиваем повреждённый Костёр (не выше максимума).
func _on_repair_tick() -> void:
	for node in get_tree().get_nodes_in_group(BARRICADE_GROUP):
		if not node.has_method("heal"):
			continue
		if node.has_method("is_damaged") and not node.is_damaged():
			continue
		node.heal(maxi(roundi(float(REPAIR_AMOUNT) * repair_multiplier), 1))
		if node is Node2D:
			_spawn_repair_beam((node as Node2D).global_position)
	_heal_campfire()


## Днём мастерская подлечивает и Костёр: campfire.heal(10) каждый тик ремонта
## (раз в REPAIR_INTERVAL = 2.0с), только если его HP меньше максимума.
func _heal_campfire() -> void:
	if DayNightManager.get_phase_name() != DayNightManager.PHASE_DAY_NAME:
		return
	var campfire: Node = get_tree().get_first_node_in_group(CAMPFIRE_GROUP)
	if campfire == null or not campfire.has_method("heal"):
		return
	if not _is_campfire_damaged(campfire):
		return
	campfire.heal(CAMPFIRE_HEAL_AMOUNT)
	if campfire is Node2D:
		_spawn_repair_beam((campfire as Node2D).global_position)


## true, если Костёр жив и его HP меньше максимума (есть что лечить).
func _is_campfire_damaged(campfire: Node) -> bool:
	if campfire.has_method("is_destroyed") and campfire.is_destroyed():
		return false
	if campfire.has_method("get_hp") and campfire.has_method("get_max_hp"):
		return int(campfire.get_hp()) < int(campfire.get_max_hp())
	return true


## Визуальный луч ремонта: пунктирная зелёная линия от мастерской к цели и
## яркая искра, летящая по ней за REPAIR_BEAM_FLIGHT_TIME; затем всё гаснет.
func _spawn_repair_beam(target_global_pos: Vector2) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var start: Vector2 = global_position
	var to_target: Vector2 = target_global_pos - start
	var distance: float = to_target.length()
	if distance < 1.0:
		return
	var dir: Vector2 = to_target / distance
	var beam: Node2D = Node2D.new()
	beam.name = "RepairBeam"
	beam.z_index = REPAIR_BEAM_Z_INDEX
	get_parent().add_child(beam)
	beam.global_position = start
	# Пунктир: набор коротких Line2D-штрихов вдоль направления к цели.
	var period: float = REPAIR_BEAM_DASH_LENGTH + REPAIR_BEAM_DASH_GAP
	var dash_start: float = 0.0
	while dash_start < distance:
		var dash_end: float = minf(dash_start + REPAIR_BEAM_DASH_LENGTH, distance)
		var dash: Line2D = Line2D.new()
		dash.name = "Dash"
		dash.width = REPAIR_BEAM_WIDTH
		dash.default_color = REPAIR_BEAM_COLOR
		dash.points = PackedVector2Array([dir * dash_start, dir * dash_end])
		beam.add_child(dash)
		dash_start += period
	# Яркая искра, летящая от мастерской к цели.
	var spark: ColorRect = ColorRect.new()
	spark.name = "Spark"
	spark.color = REPAIR_BEAM_SPARK_COLOR
	spark.size = Vector2(REPAIR_BEAM_SPARK_SIZE, REPAIR_BEAM_SPARK_SIZE)
	spark.position = -spark.size * 0.5
	spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beam.add_child(spark)
	var tween: Tween = beam.create_tween()
	tween.set_parallel(true)
	tween.tween_property(spark, "position", to_target - spark.size * 0.5, REPAIR_BEAM_FLIGHT_TIME)
	tween.tween_property(beam, "modulate:a", 0.0, REPAIR_BEAM_FLIGHT_TIME + REPAIR_BEAM_FADE_TIME)
	tween.set_parallel(false)
	tween.tween_callback(beam.queue_free)


## Возвращает Timer ремонта с именем "RepairTimer" (берёт существующий или создаёт).
func _setup_repair_timer() -> Timer:
	var timer: Timer = get_node_or_null("RepairTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "RepairTimer"
		add_child(timer)
	timer.wait_time = REPAIR_INTERVAL
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_repair_tick):
		timer.timeout.connect(_on_repair_tick)
	return timer
