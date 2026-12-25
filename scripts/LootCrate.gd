class_name LootCrate
extends Area2D
## Военный ящик для дневных вылазок.
##
## Открывается, когда внутри зоны находится Player и в радиусе SAFE_RADIUS
## нет живых врагов (группа "enemies"). Открытие занимает OPEN_TIME секунд;
## если игрок ушёл или рядом появился враг — открытие сбрасывается.
## Награда: случайно из доступных модулей (grenade / drone) или ресурсы
## (+REWARD_GEARS шестерёнок, +REWARD_SCRAP металлолома и +REWARD_WOOD дерева).
## После — ящик удаляется.
## Маска: слой 2 (Player) => значение 2. Worker тоже на слое 2, поэтому проверяем тип.

## Слой 2 = Player => битовое значение 2.
const PLAYER_LAYER_BIT: int = 2
const ENEMIES_GROUP: String = "enemies"
const OPEN_TIME: float = 1.5
## Группа для стрелок-указателей HUD (объект за пределами экрана).
const LOOT_CRATE_GROUP: String = "loot_crate"
## Полоска прогресса вскрытия над ящиком (создаётся программно в _ready).
const PROGRESS_WIDTH: float = 26.0
const PROGRESS_HEIGHT: float = 4.0
const PROGRESS_OFFSET_Y: float = -18.0
const PROGRESS_Z_INDEX: int = 20
const PROGRESS_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.75)
const PROGRESS_FILL_COLOR: Color = Color(1.0, 0.85, 0.3, 1.0)
const SAFE_RADIUS: float = 120.0
## Как часто перепроверяем зону, пока игрок стоит рядом (сек).
const RECHECK_INTERVAL: float = 0.25
const REWARD_GEARS: int = 10
const REWARD_SCRAP: int = 25
## Пакет 5: ящик руин даёт ещё и дерево (шестерёнки + дерево/лом).
const REWARD_WOOD: int = 20
const REWARD_RESOURCES: String = "resources"
const OPENING_TINT: Color = Color(1.0, 0.95, 0.6)
## Всплывающий текст награды за ящик и громкость звука шестерёнки.
const REWARD_TEXT_COLOR: Color = Color(1.0, 0.85, 0.35)
const REWARD_TEXT_OFFSET_Y: float = -20.0
const REWARD_SOUND_DB: float = -6.0

var _player_inside: bool = false
var _opening: bool = false
var _opened: bool = false
var _check_timer: Timer = null
var _open_timer: Timer = null
## Корень полоски прогресса вскрытия и её цветная заливка.
var _progress_root: Node2D = null
var _progress_fill: ColorRect = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER_BIT
	add_to_group(LOOT_CRATE_GROUP)
	_check_timer = _make_timer("CheckTimer", RECHECK_INTERVAL, false, _on_check_tick)
	_open_timer = _make_timer("OpenTimer", OPEN_TIME, true, _on_open_finished)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_open_progress()


## Полоска прогресса вскрытия заполняется по мере работы OpenTimer (1.5с),
## пока охрана убита и игрок стоит рядом; при отмене/уходе скрывается.
func _process(_delta: float) -> void:
	if _progress_root == null or _progress_fill == null:
		return
	if _opening and _open_timer != null:
		var ratio: float = 1.0 - clampf(_open_timer.time_left / OPEN_TIME, 0.0, 1.0)
		_progress_fill.size = Vector2(PROGRESS_WIDTH * ratio, PROGRESS_HEIGHT)
		if not _progress_root.visible:
			_progress_root.visible = true
	elif _progress_root.visible:
		_progress_root.visible = false
		_progress_fill.size = Vector2(0.0, PROGRESS_HEIGHT)


## Создаёт компактную полоску прогресса над ящиком (фон + заливка, ColorRect),
## как у полосок HP зомби/игрока. Изначально скрыта.
func _build_open_progress() -> void:
	if _progress_root != null:
		return
	_progress_root = Node2D.new()
	_progress_root.name = "OpenProgress"
	_progress_root.position = Vector2(0.0, PROGRESS_OFFSET_Y)
	_progress_root.z_index = PROGRESS_Z_INDEX
	_progress_root.z_as_relative = false
	_progress_root.visible = false
	var origin: Vector2 = Vector2(-PROGRESS_WIDTH * 0.5, -PROGRESS_HEIGHT * 0.5)
	var bg: ColorRect = ColorRect.new()
	bg.name = "Background"
	bg.color = PROGRESS_BG_COLOR
	bg.position = origin
	bg.size = Vector2(PROGRESS_WIDTH, PROGRESS_HEIGHT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_root.add_child(bg)
	_progress_fill = ColorRect.new()
	_progress_fill.name = "Fill"
	_progress_fill.color = PROGRESS_FILL_COLOR
	_progress_fill.position = origin
	_progress_fill.size = Vector2(0.0, PROGRESS_HEIGHT)
	_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_root.add_child(_progress_fill)
	add_child(_progress_root)


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	_player_inside = true
	_try_start_opening()
	if not _opening and not _opened:
		_check_timer.start()


func _on_body_exited(body: Node2D) -> void:
	if not body is Player:
		return
	_player_inside = false
	_check_timer.stop()
	if _opening:
		_cancel_opening()


func _on_check_tick() -> void:
	_try_start_opening()


func _try_start_opening() -> void:
	if _opening or _opened or not _player_inside:
		return
	if not _is_area_clear():
		return
	_opening = true
	_check_timer.stop()
	modulate = OPENING_TINT
	_open_timer.start()


func _cancel_opening() -> void:
	_opening = false
	_open_timer.stop()
	modulate = Color.WHITE
	if _player_inside and not _opened:
		_check_timer.start()


func _on_open_finished() -> void:
	if _opened:
		return
	# Финальная проверка: игрок всё ещё рядом и зона чистая.
	if not _player_inside or not _is_area_clear():
		_cancel_opening()
		return
	_opened = true
	_opening = false
	_grant_reward()
	queue_free()


## true, если в радиусе SAFE_RADIUS нет живых врагов (мёртвые игнорируются).
func _is_area_clear() -> bool:
	var radius_sq: float = SAFE_RADIUS * SAFE_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var enemy: Node2D = node as Node2D
		if global_position.distance_squared_to(enemy.global_position) <= radius_sq:
			return false
	return true


## Выбирает награду: модули, которых ещё нет, плюс вариант с ресурсами.
func _grant_reward() -> void:
	var options: Array[String] = [REWARD_RESOURCES]
	if GameManager.is_upgrade_available(GameManager.MODULE_GRENADE):
		options.append(GameManager.MODULE_GRENADE)
	if GameManager.is_upgrade_available(GameManager.MODULE_DRONE):
		options.append(GameManager.MODULE_DRONE)
	var reward: String = options.pick_random()
	if reward == REWARD_RESOURCES:
		GameManager.add_resource(GameManager.RES_GEARS, REWARD_GEARS)
		GameManager.add_resource(GameManager.RES_SCRAP, REWARD_SCRAP)
		GameManager.add_resource(GameManager.RES_WOOD, REWARD_WOOD)
		# Всплывающий текст и звук подбора шестерёнок из ящика.
		FloatingText.spawn(get_parent(), global_position + Vector2(0.0, REWARD_TEXT_OFFSET_Y), "+%d ⚙" % REWARD_GEARS, REWARD_TEXT_COLOR)
		SoundManager.play("gear", REWARD_SOUND_DB)
	else:
		GameManager.apply_upgrade_card(reward)


func _make_timer(node_name: String, wait: float, one_shot: bool, handler: Callable) -> Timer:
	var timer: Timer = get_node_or_null(node_name) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = node_name
		add_child(timer)
	timer.wait_time = wait
	timer.one_shot = one_shot
	timer.autostart = false
	if not timer.timeout.is_connected(handler):
		timer.timeout.connect(handler)
	return timer
