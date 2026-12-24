class_name Worker
extends CharacterBody2D
## Автономный рабочий: добывает дерево и металлолом, относит их на склад.
##
## При выборе следующей цели рабочий смотрит, какого ресурса сейчас меньше
## на складе GameManager (wood vs scrap), и идёт к ближайшему узлу этого типа.
## Если узлов предпочтительного типа нет — берёт второй тип. Так на складе
## равномерно копятся оба ресурса.
##
## Физический слой: 2 (Player) — задаётся в коде.
## Ходит напрямую, без NavigationAgent2D (экономия для веб-сборки).
##
## Конечный автомат: IDLE -> MOVE_TO_RESOURCE -> GATHERING -> MOVE_TO_STORAGE -> IDLE.

## Слой 2 = Player => бит 2.
const PLAYER_LAYER_BIT: int = 2
const STORAGE_GROUP: String = "storage"
const NODE_GROUP_SUFFIX: String = "_node"
## Геометрия стопки ресурсов за спиной.
const ICON_SIZE: float = 12.0
const ICON_STEP: float = 6.0
const ICON_BASE_Y: float = 0.0
## Покачивание при ходьбе: скорость фазы (рад/с), амплитуда (рад), плавный возврат.
const WALK_BOB_SPEED: float = 10.0
const WALK_BOB_ANGLE: float = 0.12
const WALK_BOB_RETURN_SPEED: float = 16.0
const WOOD_COLOR: Color = Color(0.541, 0.353, 0.169)
const SCRAP_COLOR: Color = Color(0.604, 0.639, 0.678)
## Тень под основанием рабочего (оврал, полупрозрачный, за визуалом).
const SHADOW_COLOR: Color = Color(0, 0, 0, 0.35)
const SHADOW_Z_INDEX: int = -1
const SHADOW_OVAL_WIDTH: float = 16.0
const SHADOW_OVAL_HEIGHT: float = 7.0

enum State { IDLE, MOVE_TO_RESOURCE, GATHERING, MOVE_TO_STORAGE }

## Предпочитаемый тип ресурса при равенстве wood и scrap на складе.
## (Основной выбор типа идёт динамически по количеству ресурсов в GameManager.)
@export_enum("wood", "scrap") var job_type: String = "wood"
@export var move_speed: float = 90.0
@export var gather_interval: float = 0.8
@export var mine_power: int = 1
@export var max_capacity: int = 5
## Дистанция, на которой считаем цель достигнутой.
@export var arrive_distance: float = 24.0
## Пауза между поисками цели в IDLE, сек (не сканируем группы каждый кадр).
@export var idle_retry_time: float = 0.5
## Необязательные иконки рюкзака; если не заданы — рисуется цветной квадрат.
@export var wood_icon: Texture2D = null
@export var scrap_icon: Texture2D = null

var backpack: Array[String] = []
var state: State = State.IDLE

var _target_resource: ResourceNode = null
var _target_storage: Node2D = null

var _gather_timer: Timer = null
var _idle_timer: Timer = null
var _hit_tween: Tween = null
## Фаза покачивания при ходьбе.
var _walk_time: float = 0.0
## Базовая X-координата якоря рюкзака (для зеркального переноса стопки за спину).
var _backpack_origin_x: float = 0.0
## Тень под основанием (Polygon2D овал).
var _shadow: Polygon2D = null

@onready var _visuals: Node2D = get_node_or_null("Visuals") as Node2D
@onready var _backpack_anchor: Node2D = get_node_or_null("Visuals/BackpackAnchor") as Node2D
@onready var _sprite: Sprite2D = get_node_or_null("Visuals/Sprite2D") as Sprite2D


func _ready() -> void:
	collision_layer = PLAYER_LAYER_BIT
	# Рабочие ни с чем не сталкиваются физически: не застревают в Костре и постройках.
	collision_mask = 0
	# Бонус вместимости из апгрейдов (GameManager: worker_capacity_bonus).
	max_capacity += int(GameManager.get_modifier("worker_capacity_bonus", 0))
	_gather_timer = _setup_timer("GatherTimer", gather_interval, false, _on_gather_tick)
	_idle_timer = _setup_timer("IdleTimer", idle_retry_time, true, _on_idle_timeout)
	_build_shadow()
	if _backpack_anchor != null:
		_backpack_origin_x = _backpack_anchor.position.x
	_apply_backpack_facing()
	_change_state(State.IDLE)


func _physics_process(_delta: float) -> void:
	match state:
		State.IDLE:
			_process_idle()
		State.MOVE_TO_RESOURCE:
			_process_move_to_resource()
		State.GATHERING:
			_process_gathering()
		State.MOVE_TO_STORAGE:
			_process_move_to_storage()
	_update_walk_animation()


## Склад забирает ресурсы через этот метод (см. StorageZone.gd).
func take_resource(res_type: String) -> bool:
	var index: int = backpack.find(res_type)
	if index == -1:
		return false
	backpack.remove_at(index)
	_update_backpack_visuals()
	return true


func is_full() -> bool:
	return backpack.size() >= max_capacity


# --- Состояния -------------------------------------------------------------

func _process_idle() -> void:
	velocity = Vector2.ZERO
	if backpack.size() >= max_capacity:
		_change_state(State.MOVE_TO_STORAGE)
		return
	# Ждём IdleTimer, чтобы не сканировать группы каждый кадр.
	if _idle_timer != null and not _idle_timer.is_stopped():
		return
	var node: ResourceNode = _find_nearest_resource()
	if node != null:
		_target_resource = node
		_change_state(State.MOVE_TO_RESOURCE)
	elif _idle_timer != null:
		_idle_timer.start()


func _process_move_to_resource() -> void:
	if not _is_target_valid():
		_change_state(State.IDLE)
		return
	var target_pos: Vector2 = _target_resource.global_position
	if global_position.distance_to(target_pos) <= arrive_distance:
		velocity = Vector2.ZERO
		_change_state(State.GATHERING)
		return
	_move_towards(target_pos)


func _process_gathering() -> void:
	velocity = Vector2.ZERO
	if not _is_target_valid():
		_return_or_idle()


func _process_move_to_storage() -> void:
	if _target_storage == null or not is_instance_valid(_target_storage):
		_target_storage = _find_nearest_storage()
		if _target_storage == null:
			_change_state(State.IDLE)
			return
	var dist: float = global_position.distance_to(_target_storage.global_position)
	if dist <= arrive_distance:
		# Стоим на складе и ждём, пока StorageZone заберёт ресурсы.
		velocity = Vector2.ZERO
		if backpack.is_empty():
			_change_state(State.IDLE)
		return
	_move_towards(_target_storage.global_position)


# --- События таймеров ------------------------------------------------------

func _on_idle_timeout() -> void:
	# Ничего не делаем: сам факт остановки таймера разрешает поиск в _process_idle.
	pass


func _on_gather_tick() -> void:
	if state != State.GATHERING:
		return
	if not _is_target_valid():
		_return_or_idle()
		return
	var extracted: int = _target_resource.mine(mine_power)
	if extracted <= 0:
		return
	# Кладём в рюкзак тип именно добытого узла (wood или scrap), а не job_type.
	var res_type: String = _target_resource.get_resource_type()
	for _i in extracted:
		if backpack.size() >= max_capacity:
			break
		backpack.append(res_type)
	_update_backpack_visuals()
	_play_hit_animation()
	if backpack.size() >= max_capacity:
		_change_state(State.MOVE_TO_STORAGE)


# --- Помощники -------------------------------------------------------------

func _change_state(new_state: State) -> void:
	state = new_state
	match new_state:
		State.IDLE:
			_target_resource = null
			if _gather_timer != null:
				_gather_timer.stop()
			if _idle_timer != null:
				_idle_timer.start()
		State.MOVE_TO_RESOURCE:
			if _gather_timer != null:
				_gather_timer.stop()
		State.GATHERING:
			if _gather_timer != null:
				_gather_timer.start()
		State.MOVE_TO_STORAGE:
			if _gather_timer != null:
				_gather_timer.stop()
			_target_storage = _find_nearest_storage()


## Если есть груз — идём сдавать, иначе возвращаемся в поиск.
func _return_or_idle() -> void:
	if backpack.size() > 0:
		_change_state(State.MOVE_TO_STORAGE)
	else:
		_change_state(State.IDLE)


func _is_target_valid() -> bool:
	return (
		_target_resource != null
		and is_instance_valid(_target_resource)
		and _target_resource.is_mineable()
	)


## Итоговая скорость с учётом апгрейдов (GameManager: worker_speed_mult).
func _get_effective_move_speed() -> float:
	return move_speed * float(GameManager.get_modifier("worker_speed_mult", 1.0))


func _move_towards(point: Vector2) -> void:
	var to_target: Vector2 = point - global_position
	if to_target.length_squared() > 0.0001:
		velocity = to_target.normalized() * _get_effective_move_speed()
	else:
		velocity = Vector2.ZERO
	move_and_slide()


## Покачивание при ходьбе (sin * 0.12), плавный возврат на месте и разворот по X.
func _update_walk_animation() -> void:
	var delta: float = get_physics_process_delta_time()
	var is_moving: bool = velocity.length_squared() > 1.0
	if _visuals != null:
		if is_moving:
			_walk_time += delta * WALK_BOB_SPEED
			_visuals.rotation = sin(_walk_time) * WALK_BOB_ANGLE
		else:
			_walk_time = 0.0
			_visuals.rotation = lerpf(_visuals.rotation, 0.0, clampf(WALK_BOB_RETURN_SPEED * delta, 0.0, 1.0))
			if absf(_visuals.rotation) < 0.001:
				_visuals.rotation = 0.0
	if _sprite != null and absf(velocity.x) > 0.01:
		_sprite.flip_h = velocity.x < 0.0
	# Стопка ресурсов всегда остаётся за спиной: при развороте влево зеркалим X якоря.
	_apply_backpack_facing()


## Зеркалит позицию стопки ресурсов при развороте спрайта по горизонтали:
## смотрит вправо (flip_h = false) — стопка слева (position.x = -abs(base_x)),
## смотрит влево (flip_h = true) — стопка справа, за спиной (position.x = +abs(base_x)).
func _apply_backpack_facing() -> void:
	if _backpack_anchor == null:
		return
	var facing_left: bool = _sprite != null and _sprite.flip_h
	var base_x: float = absf(_backpack_origin_x)
	_backpack_anchor.position.x = base_x if facing_left else -base_x


## Тип ресурса, которого сейчас меньше на складе (wood vs scrap).
## При равенстве использует job_type как приоритет по умолчанию.
func _choose_resource_type() -> String:
	var wood_count: int = GameManager.get_resource(GameManager.RES_WOOD)
	var scrap_count: int = GameManager.get_resource(GameManager.RES_SCRAP)
	if wood_count < scrap_count:
		return GameManager.RES_WOOD
	if scrap_count < wood_count:
		return GameManager.RES_SCRAP
	return GameManager.RES_SCRAP if job_type == GameManager.RES_SCRAP else GameManager.RES_WOOD


func _find_nearest_resource() -> ResourceNode:
	# Ищем узел того типа, которого на складе меньше; если таких нет — второй тип.
	var preferred: String = _choose_resource_type()
	var node: ResourceNode = _find_nearest_of_type(preferred)
	if node != null:
		return node
	var fallback: String = GameManager.RES_SCRAP if preferred == GameManager.RES_WOOD else GameManager.RES_WOOD
	return _find_nearest_of_type(fallback)


## Ближайший добываемый узел ресурса указанного типа.
func _find_nearest_of_type(res_type: String) -> ResourceNode:
	var best: ResourceNode = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group(res_type + NODE_GROUP_SUFFIX):
		if node is ResourceNode:
			var res := node as ResourceNode
			if not res.is_mineable():
				continue
			var d: float = global_position.distance_squared_to(res.global_position)
			if d < best_dist:
				best_dist = d
				best = res
	return best


func _find_nearest_storage() -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group(STORAGE_GROUP):
		if node is Node2D:
			var target := node as Node2D
			var d: float = global_position.distance_squared_to(target.global_position)
			if d < best_dist:
				best_dist = d
				best = target
	return best


## Лёгкий эффект удара (squash & stretch визуала) без шейдеров.
func _play_hit_animation() -> void:
	if _visuals == null or not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	var base_scale: Vector2 = _visuals.scale
	var squashed: Vector2 = Vector2(base_scale.x * 1.12, base_scale.y * 0.9)
	_hit_tween = create_tween()
	_hit_tween.tween_property(_visuals, "scale", squashed, 0.08)
	_hit_tween.tween_property(_visuals, "scale", base_scale, 0.16)


func _update_backpack_visuals() -> void:
	if _backpack_anchor == null:
		return
	for child in _backpack_anchor.get_children():
		child.queue_free()
	for i in backpack.size():
		var icon: Node2D = _make_icon(backpack[i])
		icon.position = Vector2(0.0, ICON_BASE_Y - float(i) * ICON_STEP)
		_backpack_anchor.add_child(icon)


## Создаёт компактную тень под основанием рабочего (оврал, z_index = -1).
func _build_shadow() -> void:
	if _shadow != null:
		return
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.z_index = SHADOW_Z_INDEX
	_shadow.color = SHADOW_COLOR
	_shadow.polygon = _make_shadow_oval(SHADOW_OVAL_WIDTH, SHADOW_OVAL_HEIGHT)
	add_child(_shadow)


## Точки овала шириной width и высотой height для тени.
func _make_shadow_oval(width: float, height: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var segments: int = 12
	for i in segments:
		var angle: float = TAU * float(i) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * Vector2(width * 0.5, height * 0.5))
	return points


## Спрайт-иконка, если назначена текстура (масштабируется под ICON_SIZE);
## иначе цветной квадрат-плейсхолдер.
func _make_icon(res_type: String) -> Node2D:
	var texture: Texture2D = wood_icon if res_type == GameManager.RES_WOOD else scrap_icon
	if texture != null:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = texture
		var tex_size: Vector2 = texture.get_size()
		if tex_size.x > 0.0:
			sprite.scale = Vector2.ONE * (ICON_SIZE / tex_size.x)
		return sprite
	var poly: Polygon2D = Polygon2D.new()
	var half: float = ICON_SIZE * 0.5
	poly.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	poly.color = WOOD_COLOR if res_type == GameManager.RES_WOOD else SCRAP_COLOR
	return poly


## Возвращает Timer с именем node_name: берёт существующий узел или создаёт в коде.
func _setup_timer(node_name: String, wait: float, one_shot: bool, handler: Callable) -> Timer:
	var timer: Timer = get_node_or_null(node_name) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = node_name
		add_child(timer)
	timer.wait_time = wait
	timer.one_shot = one_shot
	if not timer.timeout.is_connected(handler):
		timer.timeout.connect(handler)
	return timer
