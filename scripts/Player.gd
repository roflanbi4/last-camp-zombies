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

## Группа игрока (по ней HUD находит Player).
const PLAYER_GROUP: String = "player"
const ENEMIES_GROUP: String = "enemies"
## Автострельба: радиус поиска цели, интервал выстрела, урон.
const AUTO_FIRE_RANGE: float = 220.0
const AUTO_FIRE_INTERVAL: float = 0.7
const AUTO_FIRE_DAMAGE: int = 20
## Граната: урон по площади, радиус, перезарядка, длительность вспышки.
const GRENADE_DAMAGE: int = 80
const GRENADE_RADIUS: float = 100.0
const GRENADE_COOLDOWN: float = 8.0
const GRENADE_FLASH_TIME: float = 0.3
const GRENADE_RING_SEGMENTS: int = 24

@export var move_speed: float = 160.0
## Интервал авто-добычи, сек (синхронизирован с GatherTimer).
@export var gather_interval: float = 0.6
@export var mine_power: int = 1
@export var max_capacity: int = 10
## Снаряд для автострельбы (Bullet.tscn).
@export var bullet_scene: PackedScene = null

## Необязательные иконки; если не заданы — рисуется цветной квадрат-плейсхолдер.
@export var wood_icon: Texture2D = null
@export var scrap_icon: Texture2D = null

## Стек собранных ресурсов (строковые типы: "wood" / "scrap").
var backpack: Array[String] = []

var _gather_timer: Timer = null
var _auto_fire_timer: Timer = null
## Последнее ненулевое направление движения (бросок гранаты без цели).
var _last_move_dir: Vector2 = Vector2.RIGHT
## Оставшееся время перезарядки гранаты, сек (0.0 — готова).
var _grenade_cooldown_left: float = 0.0

@onready var _gather_area: Area2D = get_node_or_null("GatherArea") as Area2D
@onready var _backpack_anchor: Node2D = get_node_or_null("Visuals/BackpackAnchor") as Node2D


func _ready() -> void:
	collision_layer = PLAYER_LAYER_BIT
	if _gather_area != null:
		# Обнаруживаем только узлы ресурсов (слой 3).
		_gather_area.collision_mask = RESOURCES_LAYER_BIT
	add_to_group(PLAYER_GROUP)
	_gather_timer = _setup_gather_timer()
	_auto_fire_timer = _setup_auto_fire_timer()


func _physics_process(delta: float) -> void:
	if _grenade_cooldown_left > 0.0:
		_grenade_cooldown_left = maxf(_grenade_cooldown_left - delta, 0.0)
	var input_dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if input_dir.length_squared() > 0.0001:
		_last_move_dir = input_dir.normalized()
	velocity = input_dir * get_move_speed()
	move_and_slide()


## Итоговая скорость с учётом апгрейдов (GameManager: player_speed_mult).
func get_move_speed() -> float:
	return move_speed * float(GameManager.get_modifier("player_speed_mult", 1.0))


## Пробел (ui_accept) — бросок гранаты, если модуль выдан.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		if throw_grenade():
			get_viewport().set_input_as_handled()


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
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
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
	# Бонус добычи из апгрейдов (GameManager: gather_yield_bonus).
	extracted += int(GameManager.get_modifier("gather_yield_bonus", 0))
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


## Есть ли у игрока модуль гранаты (выдаётся из ящиков / карточек).
func has_grenade_module() -> bool:
	return bool(GameManager.get_modifier("has_grenade_module", false))


## Сколько секунд осталось до готовности гранаты (0.0 — готова). Для HUD.
func get_grenade_cooldown_left() -> float:
	return _grenade_cooldown_left


## Бросок гранаты: GRENADE_DAMAGE всем зомби в радиусе GRENADE_RADIUS вокруг точки броска.
## Точка — ближайший враг в радиусе AUTO_FIRE_RANGE, иначе — перед игроком по направлению движения.
## Возвращает true, если бросок состоялся (модуль есть и перезарядка прошла).
func throw_grenade() -> bool:
	if not has_grenade_module() or _grenade_cooldown_left > 0.0:
		return false
	_grenade_cooldown_left = GRENADE_COOLDOWN
	var center: Vector2 = _get_grenade_target()
	var radius_sq: float = GRENADE_RADIUS * GRENADE_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		if enemy.global_position.distance_squared_to(center) <= radius_sq and enemy.has_method("take_damage"):
			enemy.take_damage(GRENADE_DAMAGE)
	_play_grenade_flash(center)
	return true


func _get_grenade_target() -> Vector2:
	var enemy: Node2D = _find_nearest_enemy(AUTO_FIRE_RANGE)
	if enemy != null:
		return enemy.global_position
	return global_position + _last_move_dir * GRENADE_RADIUS


## Кольцо взрыва: Polygon2D, который плавно гаснет через Tween (без шейдеров).
func _play_grenade_flash(center: Vector2) -> void:
	if get_parent() == null:
		return
	var ring: Polygon2D = Polygon2D.new()
	var points: PackedVector2Array = PackedVector2Array()
	for i in GRENADE_RING_SEGMENTS:
		var angle: float = TAU * float(i) / float(GRENADE_RING_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * GRENADE_RADIUS)
	ring.polygon = points
	ring.color = Color(1.0, 0.6, 0.2, 0.45)
	get_parent().add_child(ring)
	ring.global_position = center
	var tween: Tween = ring.create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, GRENADE_FLASH_TIME)
	tween.tween_callback(ring.queue_free)


## Ближайший живой враг из группы "enemies" в заданном радиусе (или null).
func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	var range_sq: float = radius * radius
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var d: float = global_position.distance_squared_to(enemy.global_position)
		if d <= range_sq and d < best_dist:
			best_dist = d
			best = enemy
	return best


## Автострельба: каждые AUTO_FIRE_INTERVAL сек выстрел по ближайшему врагу в радиусе AUTO_FIRE_RANGE.
func _on_auto_fire_tick() -> void:
	# Модуль «Разведдрон» ускоряет автострельбу вдвое.
	if bool(GameManager.get_modifier("has_drone_module", false)):
		_auto_fire_timer.wait_time = AUTO_FIRE_INTERVAL * 0.5
	if bullet_scene == null or get_parent() == null:
		return
	var target: Node2D = _find_nearest_enemy(AUTO_FIRE_RANGE)
	if target == null:
		return
	var instance: Node = bullet_scene.instantiate()
	get_parent().add_child(instance)
	if instance is Node2D:
		(instance as Node2D).global_position = global_position
	if instance is Bullet:
		(instance as Bullet).launch(target.global_position - global_position, AUTO_FIRE_DAMAGE)


## Возвращает Timer автострельбы с именем "AutoFireTimer" (берёт существующий или создаёт).
func _setup_auto_fire_timer() -> Timer:
	var timer: Timer = get_node_or_null("AutoFireTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "AutoFireTimer"
		add_child(timer)
	timer.wait_time = AUTO_FIRE_INTERVAL
	timer.one_shot = false
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_auto_fire_tick):
		timer.timeout.connect(_on_auto_fire_tick)
	return timer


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
