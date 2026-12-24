class_name StorageZone
extends Area2D
## Склад лагеря. По таймеру забирает ресурсы из рюкзаков игроков и рабочих
## через take_resource() и начисляет их в GameManager.
##
## Группа: "storage" (добавляется в _ready).
## Маска: слой 2 (Player) => бит 2 — ловит Player и Worker.

## Слой 2 = Player => бит 2.
const PLAYER_LAYER_BIT: int = 2
const STORAGE_GROUP: String = "storage"
## Слой плоского наземного объекта: паллета склада под персонажами (z = 0).
const FLAT_GROUND_Z_INDEX: int = -5

## Интервал сбора ресурсов со стоящих внутри тел, сек.
@export var drain_interval: float = 0.1

var _drain_timer: Timer = null


func _ready() -> void:
	add_to_group(STORAGE_GROUP)
	# Плоский наземный объект: персонажи ходят поверх паллеты склада.
	z_index = FLAT_GROUND_Z_INDEX
	# Ловим только игроков и рабочих (слой 2).
	collision_mask = PLAYER_LAYER_BIT
	_drain_timer = _setup_timer("DrainTimer")


func _setup_timer(node_name: String) -> Timer:
	var timer: Timer = get_node_or_null(node_name) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = node_name
		add_child(timer)
	timer.wait_time = drain_interval
	timer.one_shot = false
	timer.autostart = true
	timer.start()
	if not timer.timeout.is_connected(_on_drain_tick):
		timer.timeout.connect(_on_drain_tick)
	return timer


func _on_drain_tick() -> void:
	for body in get_overlapping_bodies():
		_drain_body(body)


func _drain_body(body: Node2D) -> void:
	# Реагируем только на носителей рюкзака (Player / Worker).
	if not (body is Player or body is Worker):
		return
	_drain_type(body, GameManager.RES_WOOD)
	_drain_type(body, GameManager.RES_SCRAP)


## Сливает один тип ресурса пачкой (одно начисление => один сигнал).
func _drain_type(body: Node2D, res_type: String) -> void:
	if _take_one(body, res_type):
		GameManager.add_resource(res_type, 1)



func _take_one(body: Node2D, res_type: String) -> bool:
	if body is Player:
		return (body as Player).take_resource(res_type)
	if body is Worker:
		return (body as Worker).take_resource(res_type)
	return false
