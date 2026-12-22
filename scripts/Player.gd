class_name Player
extends CharacterBody2D
## Игрок: top-down движение и авто-добыча ближайшего ресурса в зоне GatherArea.
##
## Физический слой: 2 (Player) — задаётся в коде.
## Маска GatherArea: слой 3 (Resources) => бит 4.
## Визуальная стопка ресурсов кладётся в узел "Visuals/BackpackAnchor".

## Слой 2 = Player => бит 2; слой 3 = Resources => бит 4.
const PLAYER_LAYER_BIT: int = 2
const RESOURCES_LAYER_BIT: int = 4
## Геометрия стопки ресурсов за спиной.
const ICON_SIZE: float = 6.0
const ICON_STEP: float = 5.0
const ICON_BASE_Y: float = 0.0
## Плейсхолдер-цвета (если текстуры не назначены).
const WOOD_COLOR: Color = Color(0.541, 0.353, 0.169)
const SCRAP_COLOR: Color = Color(0.604, 0.639, 0.678)

@export var move_speed: float = 160.0
## Интервал авто-добычи, сек (синхронизирован с GatherTimer).
@export var gather_interval: float = 0.6
@export var mine_power: int = 1
@export var max_capacity: int = 10

## Необязательные иконки; если не заданы — рисуется цветной квадрат-плейсхолдер.
@export var wood_icon: Texture2D = null
@export var scrap_icon: Texture2D = null

## Стек собранных ресурсов (строковые типы: "wood" / "scrap").
var backpack: Array[String] = []

var _gather_timer: Timer = null

@onready var _gather_area: Area2D = get_node_or_null("GatherArea") as Area2D
@onready var _backpack_anchor: Node2D = get_node_or_null("Visuals/BackpackAnchor") as Node2D


func _ready() -> void:
	collision_layer = PLAYER_LAYER_BIT
	if _gather_area != null:
		# Обнаруживаем только узлы ресурсов (слой 3).
		_gather_area.collision_mask = RESOURCES_LAYER_BIT
	_gather_timer = _setup_gather_timer()


func _physics_process(_delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_dir * move_speed
	move_and_slide()


## Забирает одну единицу ресурса указанного типа из рюкзака (вызывает StorageZone).
func take_resource(res_type: String) -> bool:
	var index: int = backpack.find(res_type)
	if index == -1:
		return false
	backpack.remove_at(index)
	_update_backpack_visuals()
	return true


func is_full() -> bool:
	return backpack.size() >= max_capacity


func _setup_gather_timer() -> Timer:
	var timer: Timer = get_node_or_null("GatherTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "GatherTimer"
		add_child(timer)
	timer.wait_time = gather_interval
	timer.one_shot = false
	timer.autostart = true
	if not timer.timeout.is_connected(_on_gather_tick):
		timer.timeout.connect(_on_gather_tick)
	return timer


func _on_gather_tick() -> void:
	if is_full():
		return
	var node: ResourceNode = _find_nearest_mineable()
	if node == null:
		return
	var extracted: int = node.mine(mine_power)
	if extracted <= 0:
		return
	for _i in extracted:
		if is_full():
			break
		backpack.append(node.get_resource_type())
	_update_backpack_visuals()


## Находит ближайший добываемый узел среди тел внутри GatherArea.
func _find_nearest_mineable() -> ResourceNode:
	if _gather_area == null:
		return null
	var best: ResourceNode = null
	var best_dist: float = INF
	for body in _gather_area.get_overlapping_bodies():
		if body is ResourceNode:
			var res := body as ResourceNode
			if not res.is_mineable():
				continue
			var d: float = global_position.distance_squared_to(res.global_position)
			if d < best_dist:
				best_dist = d
				best = res
	return best


func _update_backpack_visuals() -> void:
	if _backpack_anchor == null:
		return
	for child in _backpack_anchor.get_children():
		child.queue_free()
	for i in backpack.size():
		var icon: Node2D = _make_icon(backpack[i])
		icon.position = Vector2(0.0, ICON_BASE_Y - float(i) * ICON_STEP)
		_backpack_anchor.add_child(icon)


## Спрайт-иконка, если назначена текстура; иначе цветной квадрат-плейсхолдер.
func _make_icon(res_type: String) -> Node2D:
	var texture: Texture2D = wood_icon if res_type == GameManager.RES_WOOD else scrap_icon
	if texture != null:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = texture
		return sprite
	var poly: Polygon2D = Polygon2D.new()
	var half: float = ICON_SIZE * 0.5
	poly.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	poly.color = WOOD_COLOR if res_type == GameManager.RES_WOOD else SCRAP_COLOR
	return poly
