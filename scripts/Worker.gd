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
## Группа всех рабочих: по ней считается мягкое расталкивание (separation).
const WORKERS_GROUP: String = "workers"
## Максимальное количество рабочих в лагере (лимит найма в BuildZone и спасения).
const MAX_WORKERS: int = 6
## Расталкивание: радиус действия (px), сила отталкивания (px/s) и скорость
## сглаживания вектора (1/с), чтобы рабочие не слипались друг в друга.
const SEPARATION_RADIUS: float = 26.0
const SEPARATION_FORCE: float = 55.0
const SEPARATION_SMOOTHING: float = 12.0
## Индивидуальное смещение точки подхода к узлу/складу (в пределах ±18 px),
## чтобы рабочие бежали рядом, а не в одну точку.
const APPROACH_OFFSET_RANGE: float = 18.0
## Компактный бейдж рюкзака: иконка ресурса 9x9 + подпись количества «N/M»
## над головой рабочего (вместо высокой стопки спрайтов за спиной).
const ICON_SIZE: float = 9.0
## Верх бейджа в координатах персонажа (над головой; спрайт 32x32 => голова на y = -16).
const BADGE_Y_OFFSET: float = -35.0
const BADGE_ICON_GAP: int = 2
const BADGE_FONT_SIZE: int = 9
const BADGE_TEXT_COLOR: Color = Color(1.0, 0.97, 0.85, 1.0)
const BADGE_TEXT_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.95)
const BADGE_TEXT_OUTLINE_SIZE: int = 3
const BADGE_BG_COLOR: Color = Color(0.06, 0.07, 0.09, 0.72)
const BADGE_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
const BADGE_PADDING: int = 2
## Слой отрисовки плашки рюкзака: 0 относительно корня Worker (z_as_relative = true).
## Плашка должна Y-сортироваться вместе с рабочим и скрываться за кронами деревьев,
## поэтому никакого z_index > 0 (он бы поднял её поверх деревьев с z = 0).
const BADGE_Z_INDEX: int = 0
## Покачивание при ходьбе: скорость фазы (рад/с), амплитуда (рад), плавный возврат.
const WALK_BOB_SPEED: float = 10.0
const WALK_BOB_ANGLE: float = 0.12
const WALK_BOB_RETURN_SPEED: float = 16.0
const WOOD_COLOR: Color = Color(0.541, 0.353, 0.169)
const SCRAP_COLOR: Color = Color(0.604, 0.639, 0.678)
## Громкость звука добычи рабочего (дБ), та же, что у ResourceNode.MINE_SOUND_DB.
## Проигрывается позиционно через SoundManager.play_at(): далёкие рабочие
## (дальше 650 px от игрока) не слышны, ближе — плавно затухают.
const MINE_SOUND_DB: float = -8.0
## Всплывающий текст «+1» при сдаче ресурса на склад: цвет по типу и смещение над складом.
const WOOD_DELIVER_TEXT_COLOR: Color = Color(0.85, 0.6, 0.35)
const SCRAP_DELIVER_TEXT_COLOR: Color = Color(0.75, 0.8, 0.85)
const DELIVER_TEXT_OFFSET_Y: float = -26.0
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
## Компактный бейдж рюкзака (создаётся лениво в _update_backpack_visuals).
var _backpack_badge: PanelContainer = null
var _backpack_badge_row: HBoxContainer = null
var _backpack_badge_label: Label = null
## Иконки в бейдже: одна (wood/scrap) или две (wood + scrap при смешанном грузе).
var _backpack_badge_icons: Array[Control] = []
## Текущий набор иконок: "wood", "scrap" или "mixed".
var _backpack_badge_icon_key: String = ""
## Тень под основанием (Polygon2D овал).
var _shadow: Polygon2D = null
## Индивидуальное смещение точки подхода к ресурсу/складу (±18 px), задаётся при спавне.
var _approach_offset: Vector2 = Vector2.ZERO
## Сглаженный вектор расталкивания от других рабочих (px/s).
var _separation_velocity: Vector2 = Vector2.ZERO

@onready var _visuals: Node2D = get_node_or_null("Visuals") as Node2D
@onready var _backpack_anchor: Node2D = get_node_or_null("Visuals/BackpackAnchor") as Node2D
@onready var _sprite: Sprite2D = get_node_or_null("Visuals/Sprite2D") as Sprite2D


func _ready() -> void:
	collision_layer = PLAYER_LAYER_BIT
	# Рабочие ни с чем не сталкиваются физически: не застревают в Костре и постройках.
	collision_mask = 0
	# Группа "workers" — для мягкого расталкивания рабочих друг от друга.
	add_to_group(WORKERS_GROUP)
	# Индивидуальное смещение точки подхода вокруг узла добычи и склада (±18 px).
	_approach_offset = Vector2(
		randf_range(-APPROACH_OFFSET_RANGE, APPROACH_OFFSET_RANGE),
		randf_range(-APPROACH_OFFSET_RANGE, APPROACH_OFFSET_RANGE))
	_gather_timer = _setup_timer("GatherTimer", gather_interval, false, _on_gather_tick)
	_idle_timer = _setup_timer("IdleTimer", idle_retry_time, true, _on_idle_timeout)
	_build_shadow()
	if _backpack_anchor != null:
		_backpack_origin_x = _backpack_anchor.position.x
	_apply_backpack_facing()
	_change_state(State.IDLE)


func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			_process_idle()
		State.MOVE_TO_RESOURCE:
			_process_move_to_resource()
		State.GATHERING:
			_process_gathering()
		State.MOVE_TO_STORAGE:
			_process_move_to_storage()
	# Мягкое расталкивание: добавляем плавный вектор отталкивания к скорости
	# и только потом двигаем тело (move_and_slide вызывается один раз здесь).
	_separation_velocity = _compute_separation_velocity(delta)
	velocity += _separation_velocity
	move_and_slide()
	_update_walk_animation()


## Склад забирает ресурсы через этот метод (см. StorageZone.gd).
## При сдаче единицы ресурса над складом всплывает «+1» соответствующего цвета.
func take_resource(res_type: String) -> bool:
	var index: int = backpack.find(res_type)
	if index == -1:
		return false
	backpack.remove_at(index)
	_update_backpack_visuals()
	_spawn_deliver_text(res_type)
	return true


## Всплывающий текст «+1» над складом (коричневый — дерево, серо-голубой — лом).
func _spawn_deliver_text(res_type: String) -> void:
	if get_parent() == null or not is_inside_tree():
		return
	var storage: Node2D = _target_storage
	if storage == null or not is_instance_valid(storage):
		storage = _find_nearest_storage()
	if storage == null:
		return
	var color: Color = WOOD_DELIVER_TEXT_COLOR if res_type == GameManager.RES_WOOD else SCRAP_DELIVER_TEXT_COLOR
	var jitter_x: float = randf_range(-6.0, 6.0)
	FloatingText.spawn(
		get_parent(),
		storage.global_position + Vector2(jitter_x, DELIVER_TEXT_OFFSET_Y),
		"+1",
		color
	)


## Текущая вместимость рюкзака с учётом карточки «Большие рюкзаки»
## (GameManager: worker_capacity_bonus). Считается на лету, чтобы карточка
## действовала и на уже нанятых рабочих, а не только на новых.
func get_max_capacity() -> int:
	return max_capacity + int(GameManager.get_modifier("worker_capacity_bonus", 0))


func is_full() -> bool:
	return backpack.size() >= get_max_capacity()


# --- Состояния -------------------------------------------------------------

func _process_idle() -> void:
	velocity = Vector2.ZERO
	if backpack.size() >= get_max_capacity():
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
	# Точка подхода смещена индивидуально (±18 px), чтобы рабочие не слипались у узла.
	var target_pos: Vector2 = _target_resource.global_position + _approach_offset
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
	# Точка подхода к складу тоже индивидуально смещена (±18 px).
	var storage_pos: Vector2 = _target_storage.global_position + _approach_offset
	var dist: float = global_position.distance_to(storage_pos)
	if dist <= arrive_distance:
		# Стоим на складе и ждём, пока StorageZone заберёт ресурсы.
		velocity = Vector2.ZERO
		if backpack.is_empty():
			_change_state(State.IDLE)
		return
	_move_towards(storage_pos)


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
	# Звук добычи проигрываем сами (позиционно, см. play_at), поэтому у узла
	# отключаем обычный звук, чтобы не было двойного воспроизведения.
	var extracted: int = _target_resource.mine(mine_power, false)
	if extracted <= 0:
		return
	# Кладём в рюкзак тип именно добытого узла (wood или scrap), а не job_type.
	var res_type: String = _target_resource.get_resource_type()
	SoundManager.play_at(
		"clank" if res_type == GameManager.RES_SCRAP else "chop",
		_target_resource.global_position,
		MINE_SOUND_DB)
	for _i in extracted:
		if backpack.size() >= get_max_capacity():
			break
		backpack.append(res_type)
	_update_backpack_visuals()
	_play_hit_animation()
	if backpack.size() >= get_max_capacity():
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


## Плавный вектор расталкивания от других рабочих из группы "workers".
## Если дистанция меньше SEPARATION_RADIUS (26 px), к скорости добавляется
## отталкивание силой до SEPARATION_FORCE (~55 px/s), сглаженное по времени.
func _compute_separation_velocity(delta: float) -> Vector2:
	var push: Vector2 = Vector2.ZERO
	for node in get_tree().get_nodes_in_group(WORKERS_GROUP):
		if node == self or not (node is Node2D):
			continue
		if node.is_queued_for_deletion():
			continue
		var other: Node2D = node as Node2D
		var diff: Vector2 = global_position - other.global_position
		var dist: float = diff.length()
		if dist >= SEPARATION_RADIUS:
			continue
		if dist < 0.001:
			# Полностью совпали — расталкиваем в случайную сторону.
			diff = Vector2.RIGHT.rotated(randf() * TAU)
			dist = 0.001
		# Чем ближе сосед, тем сильнее толчок (линейно от 0 на радиусе до 1 в центре).
		var strength: float = clampf((SEPARATION_RADIUS - dist) / SEPARATION_RADIUS, 0.0, 1.0)
		push += diff.normalized() * SEPARATION_FORCE * strength
	if push.length() > SEPARATION_FORCE:
		push = push.normalized() * SEPARATION_FORCE
	return _separation_velocity.lerp(push, clampf(SEPARATION_SMOOTHING * delta, 0.0, 1.0))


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
	# После зеркального сдвига якоря переставляем бейдж, чтобы он остался по центру.
	_layout_backpack_badge()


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


## Обновляет компактный бейдж рюкзака над головой: иконки ресурсов 9x9 и подпись.
## Только один тип — одна иконка и «N/M»; дерево и лом вместе — обе иконки и
## «дерево+лом/всего» (например, «5+5/10»).
func _update_backpack_visuals() -> void:
	if _backpack_anchor == null:
		return
	_ensure_backpack_badge()
	if _backpack_badge == null:
		return
	if backpack.is_empty():
		_backpack_badge.visible = false
		return
	_backpack_badge.visible = true
	var wood_count: int = _count_backpack_type(GameManager.RES_WOOD)
	var scrap_count: int = backpack.size() - wood_count
	var icon_key: String = _badge_icon_key(wood_count, scrap_count)
	if icon_key != _backpack_badge_icon_key:
		_set_backpack_badge_icons(icon_key)
	var capacity: int = get_max_capacity()
	if wood_count > 0 and scrap_count > 0:
		_backpack_badge_label.text = "%d+%d/%d" % [wood_count, scrap_count, capacity]
	else:
		_backpack_badge_label.text = "%d/%d" % [backpack.size(), capacity]
	_layout_backpack_badge()


## Создаёт компактный бейдж (тёмная плашка + иконка + счётчик) один раз.
func _ensure_backpack_badge() -> void:
	if _backpack_badge != null and is_instance_valid(_backpack_badge):
		return
	if _backpack_anchor == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "BackpackBadge"
	panel.z_as_relative = true
	panel.z_index = BADGE_Z_INDEX
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BADGE_BG_COLOR
	style.border_color = BADGE_BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = float(BADGE_PADDING)
	style.content_margin_right = float(BADGE_PADDING)
	style.content_margin_top = float(BADGE_PADDING)
	style.content_margin_bottom = float(BADGE_PADDING)
	panel.add_theme_stylebox_override("panel", style)
	_backpack_badge_row = HBoxContainer.new()
	_backpack_badge_row.name = "Row"
	_backpack_badge_row.add_theme_constant_override("separation", BADGE_ICON_GAP)
	_backpack_badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_backpack_badge_row)
	_backpack_badge_label = Label.new()
	_backpack_badge_label.name = "Count"
	_backpack_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_backpack_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_backpack_badge_label.add_theme_font_size_override("font_size", BADGE_FONT_SIZE)
	_backpack_badge_label.add_theme_color_override("font_color", BADGE_TEXT_COLOR)
	_backpack_badge_label.add_theme_color_override("font_outline_color", BADGE_TEXT_OUTLINE_COLOR)
	_backpack_badge_label.add_theme_constant_override("outline_size", BADGE_TEXT_OUTLINE_SIZE)
	_backpack_badge_row.add_child(_backpack_badge_label)
	panel.visible = false
	_backpack_anchor.add_child(panel)
	_backpack_badge = panel


## Иконка ресурса 9x9 внутри бейджа: текстура или цветной квадрат-плейсхолдер.
func _make_badge_icon(res_type: String) -> Control:
	var texture: Texture2D = wood_icon if res_type == GameManager.RES_WOOD else scrap_icon
	if texture != null:
		var sprite: TextureRect = TextureRect.new()
		sprite.name = "Icon"
		sprite.texture = texture
		sprite.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return sprite
	var square: ColorRect = ColorRect.new()
	square.name = "Icon"
	square.color = WOOD_COLOR if res_type == GameManager.RES_WOOD else SCRAP_COLOR
	square.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	square.size = Vector2(ICON_SIZE, ICON_SIZE)
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return square


## Пересобирает набор иконок бейджа: "wood", "scrap" или "mixed" (обе иконки).
func _set_backpack_badge_icons(icon_key: String) -> void:
	_backpack_badge_icon_key = icon_key
	for icon in _backpack_badge_icons:
		if icon != null and is_instance_valid(icon):
			if icon.get_parent() == _backpack_badge_row:
				_backpack_badge_row.remove_child(icon)
			icon.queue_free()
	_backpack_badge_icons.clear()
	var types: Array[String] = []
	if icon_key == "mixed":
		types = [GameManager.RES_WOOD, GameManager.RES_SCRAP]
	else:
		types = [icon_key]
	for i in types.size():
		var icon: Control = _make_badge_icon(types[i])
		_backpack_badge_row.add_child(icon)
		_backpack_badge_row.move_child(icon, i)
		_backpack_badge_icons.append(icon)


## Ключ набора иконок бейджа по содержимому рюкзака.
func _badge_icon_key(wood_count: int, scrap_count: int) -> String:
	if wood_count > 0 and scrap_count > 0:
		return "mixed"
	if scrap_count > 0:
		return GameManager.RES_SCRAP
	return GameManager.RES_WOOD


## Количество ресурса указанного типа в рюкзаке.
func _count_backpack_type(res_type: String) -> int:
	var count: int = 0
	for res in backpack:
		if res == res_type:
			count += 1
	return count


## Ставит бейдж над головой по центру якоря (якорь уже зеркалится по X при развороте).
func _layout_backpack_badge() -> void:
	if _backpack_badge == null or _backpack_anchor == null:
		return
	_backpack_badge.reset_size()
	var top_y: float = BADGE_Y_OFFSET - _backpack_anchor.position.y
	# Компенсируем зеркальный сдвиг якоря по X: плашка всегда по центру персонажа.
	var center_x: float = -_backpack_anchor.position.x - _backpack_badge.size.x * 0.5
	_backpack_badge.position = Vector2(center_x, top_y)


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
