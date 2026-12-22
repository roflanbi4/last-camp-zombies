class_name BuildZone
extends Area2D
## Универсальная зона постройки лагеря.
##
## Пока Player стоит внутри (маска = слой 2, Player), по Timer (0.1с) плавно
## списывает по 1 единице ресурса (сначала wood, затем scrap) из GameManager
## через spend_resources(), пока не соберётся полная стоимость текущего уровня.
## По завершении оплаты: спавнит target_scene в родителя, увеличивает общий
## счётчик построек этого типа и либо убирает зону (is_one_time = true — стены,
## турели, ловушки), либо сбрасывает прогресс для повторного найма
## (is_one_time = false — палатка рабочих).
##
## Цена растёт по формуле: cost = base_cost * pow(cost_multiplier, build_count).
## Группа: "build_zone" (добавляется в _ready).

## Маска: слой 2 (Player) => бит 2 — реагируем на игрока и рабочих.
const PLAYER_LAYER_BIT: int = 2
const BUILD_ZONE_GROUP: String = "build_zone"

## Интервал плавного списания ресурсов, сек.
const PAY_INTERVAL: float = 0.1

## Общий на процесс счётчик построек по типу (ключ — building_name).
## Нужен, чтобы одна и та же постройка дорожала при повторных возведениях.
static var _build_counts: Dictionary[String, int] = {}

## Отображаемое имя постройки (например, "barricade", "turret", "worker").
@export var building_name: String = "barricade"
## Базовая стоимость в wood за первое возведение.
@export var base_wood_cost: int = 10
## Базовая стоимость в scrap за первое возведение.
@export var base_scrap_cost: int = 0
## Множитель удорожания за каждую уже построенную единицу этого типа.
@export var cost_multiplier: float = 1.25
## Сцена, которая будет заспавнена по завершении оплаты.
@export var target_scene: PackedScene = null
## true  — зона одноразовая (после постройки исчезает).
## false — зона многоразовая (сбрасывает прогресс для повторного найма).
@export var is_one_time: bool = true

## Сколько wood уже оплачено в текущей постройке.
var _paid_wood: int = 0
## Сколько scrap уже оплачено в текущей постройке.
var _paid_scrap: int = 0
var _is_completed: bool = false
var _player_inside: bool = false
var _pay_timer: Timer = null
var _label: Label = null


func _ready() -> void:
	# Ловим только игроков и рабочих (слой 2).
	collision_mask = PLAYER_LAYER_BIT
	add_to_group(BUILD_ZONE_GROUP)
	_label = _find_label()
	_pay_timer = _setup_timer()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_refresh_label()


## Общий счётчик построек указанного типа (для пересчёта цены).
func get_build_count() -> int:
	var count: int = _build_counts.get(building_name, 0)
	return count


## Полная стоимость текущего уровня в wood.
func get_wood_cost() -> int:
	return roundi(float(base_wood_cost) * pow(cost_multiplier, float(get_build_count())))


## Полная стоимость текущего уровня в scrap.
func get_scrap_cost() -> int:
	return roundi(float(base_scrap_cost) * pow(cost_multiplier, float(get_build_count())))


func get_paid_wood() -> int:
	return _paid_wood


func get_paid_scrap() -> int:
	return _paid_scrap


func is_completed() -> bool:
	return _is_completed


# --- Зона / таймер ----------------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	# Платит только игрок (рабочие игнорируются).
	if not (body is Player):
		return
	_player_inside = true
	if not _is_completed and _pay_timer != null:
		_pay_timer.start()


func _on_body_exited(body: Node2D) -> void:
	if not (body is Player):
		return
	_player_inside = false
	if _pay_timer != null:
		_pay_timer.stop()


## Один тик оплаты: списывает не более 1 единицы ресурса за такт.
func _on_pay_tick() -> void:
	if _is_completed:
		return
	# Подстраховка: если игрок уже вышел между тиками — останавливаемся.
	if not _player_inside:
		if _pay_timer != null:
			_pay_timer.stop()
		return
	if _paid_wood < get_wood_cost():
		if GameManager.spend_resources(1, 0):
			_paid_wood += 1
			_refresh_label()
		return
	if _paid_scrap < get_scrap_cost():
		if GameManager.spend_resources(0, 1):
			_paid_scrap += 1
			_refresh_label()
		return
	# Вся стоимость собрана.
	_complete()


# --- Завершение постройки ---------------------------------------------------

func _complete() -> void:
	_is_completed = true
	if _pay_timer != null:
		_pay_timer.stop()
	_spawn_building()
	_register_build()
	if is_one_time:
		_consume_zone()
	else:
		_reset_progress()


## Спавнит целевую сцену в родителя зоны на её позиции.
func _spawn_building() -> void:
	if target_scene == null:
		push_warning("BuildZone '%s': target_scene не назначена." % building_name)
		return
	var target_parent: Node = get_parent()
	if target_parent == null:
		push_warning("BuildZone '%s': нет родителя для спавна." % building_name)
		return
	var instance: Node = target_scene.instantiate()
	if instance is Node2D:
		(instance as Node2D).position = position
	target_parent.add_child(instance)


## Увеличивает счётчик построек этого типа для пересчёта следующей цены.
func _register_build() -> void:
	_build_counts[building_name] = get_build_count() + 1


## Одноразовая зона: убираемся после постройки.
func _consume_zone() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	hide()
	queue_free()


## Многоразовая зона: сбрасываем прогресс и продолжаем оплату следующей постройки.
func _reset_progress() -> void:
	_is_completed = false
	_paid_wood = 0
	_paid_scrap = 0
	_refresh_label()
	if _player_inside and _pay_timer != null:
		_pay_timer.start()


# --- HUD-подсказка ----------------------------------------------------------

## Обновляет дочерний Label (если есть) остатком цены для игрока.
func _refresh_label() -> void:
	if _label == null:
		return
	var wood_left: int = maxi(get_wood_cost() - _paid_wood, 0)
	var scrap_left: int = maxi(get_scrap_cost() - _paid_scrap, 0)
	_label.text = _format_cost(wood_left, scrap_left)


func _format_cost(wood_left: int, scrap_left: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if wood_left > 0:
		parts.append("Wood %d" % wood_left)
	if scrap_left > 0:
		parts.append("Scrap %d" % scrap_left)
	if parts.is_empty():
		parts.append("Ready")
	return "%s\n%s" % [building_name, "  ".join(parts)]


## Ищет узел Label: сначала по именам "Label"/"CostLabel", затем любой дочерний.
func _find_label() -> Label:
	var named: Label = get_node_or_null("Label") as Label
	if named != null:
		return named
	named = get_node_or_null("CostLabel") as Label
	if named != null:
		return named
	for child in get_children():
		if child is Label:
			return child as Label
	return null


## Возвращает Timer оплаты с именем "PayTimer" (берёт существующий или создаёт).
func _setup_timer() -> Timer:
	var timer: Timer = get_node_or_null("PayTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "PayTimer"
		add_child(timer)
	timer.wait_time = PAY_INTERVAL
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_pay_tick):
		timer.timeout.connect(_on_pay_tick)
	return timer


## Сбрасывает глобальный счётчик построек (новая игра / перезапуск уровня).
static func reset_build_counts() -> void:
	_build_counts.clear()
