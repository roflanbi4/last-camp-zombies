class_name RescuableSurvivor
extends Area2D
## Заблокированный выживший на краю карты.
##
## Когда Player подходит и в GameManager хватает дерева (rescue_wood_cost),
## списывает дерево, спавнит Worker на своей позиции и удаляется.
## Если дерева не хватает — ждёт: при изменении ресурсов проверяем снова,
## пока игрок стоит в зоне. Worker тоже на слое 2, поэтому проверяем тип Player.

## Слой 2 = Player => битовое значение 2.
const PLAYER_LAYER_BIT: int = 2
## Группа для стрелок-указателей HUD (объект за пределами экрана).
const RESCUABLE_SURVIVOR_GROUP: String = "rescuable_survivor"
## Группа всех рабочих в лагере (для проверки лимита).
const WORKERS_GROUP: String = "workers"
## Награда шестерёнками, если лимит рабочих уже достигнут (вместо спавна).
const WORKER_LIMIT_GEARS_REWARD: int = 15
## Всплывающий текст при достигнутом лимите рабочих: цвет, смещение и текст.
const LIMIT_TEXT_COLOR: Color = Color(1.0, 0.85, 0.35)
const LIMIT_TEXT_OFFSET_Y: float = -26.0
const LIMIT_TEXT: String = "Лимит рабочих! +15 шест."
## Группа игрока (Player добавляет себя в неё в _ready).
const PLAYER_GROUP: String = "player"
## Радиус надёжного спасения, px: в _process игрок проверяется по дистанции,
## без опоры только на сигналы коллизии (в Web они могут не сработать).
const RESCUE_RADIUS: float = 48.0

@export var rescue_wood_cost: int = 10
## Сцена рабочего (Worker.tscn), которого получит игрок.
@export var worker_scene: PackedScene = null

var _player_inside: bool = false
var _rescued: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER_BIT
	add_to_group(RESCUABLE_SURVIVOR_GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameManager.resources_changed.connect(_on_resources_changed)


## Надёжная проверка в Web: каждый кадр сравниваем дистанцию до игрока из группы
## "player". Если игрок ближе RESCUE_RADIUS и хватает дерева — спасаем напрямую,
## не дожидаясь сигналов body_entered/body_exited.
func _process(_delta: float) -> void:
	if _rescued:
		return
	if not _is_player_within_rescue_radius():
		return
	_player_inside = true
	if GameManager.has_resources(rescue_wood_cost, 0):
		_try_rescue()


## Есть ли живой игрок в радиусе RESCUE_RADIUS от выжившего.
func _is_player_within_rescue_radius() -> bool:
	if not is_inside_tree():
		return false
	var radius_sq: float = RESCUE_RADIUS * RESCUE_RADIUS
	for node in get_tree().get_nodes_in_group(PLAYER_GROUP):
		if not (node is Node2D):
			continue
		var player_node: Node2D = node as Node2D
		if player_node is Player and (player_node as Player).is_dead:
			continue
		if global_position.distance_squared_to(player_node.global_position) <= radius_sq:
			return true
	return false


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	_player_inside = true
	_try_rescue()


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_player_inside = false


func _on_resources_changed(_wood: int, _scrap: int) -> void:
	_try_rescue()


func _try_rescue() -> void:
	if _rescued or not _player_inside:
		return
	if worker_scene == null:
		push_warning("RescuableSurvivor: worker_scene не назначена.")
		return
	if not GameManager.has_resources(rescue_wood_cost, 0):
		return
	# Ставим флаг ДО списания: spend_resources() эмитит resources_changed,
	# который синхронно вызывает _try_rescue() повторно в том же кадре (до
	# queue_free()). Без флага выживший спавнил бы несколько рабочих сразу.
	_rescued = true
	if not GameManager.spend_resources(rescue_wood_cost, 0):
		# Подстраховка: ресурсов не хватило — разрешаем повторную попытку.
		_rescued = false
		return
	if _is_worker_limit_reached():
		_reward_gears_for_extra_worker()
	else:
		_spawn_worker()
	queue_free()


## Сколько рабочих сейчас в лагере (группа "workers").
func _get_worker_count() -> int:
	if not is_inside_tree():
		return 0
	return get_tree().get_nodes_in_group(WORKERS_GROUP).size()


## Достигнут ли лимит рабочих (Worker.MAX_WORKERS).
func _is_worker_limit_reached() -> bool:
	return _get_worker_count() >= Worker.MAX_WORKERS


## Лимит рабочих достигнут: вместо лишнего рабочего начисляем шестерёнки
## и показываем всплывающий текст над местом спасения.
func _reward_gears_for_extra_worker() -> void:
	GameManager.add_resource(GameManager.RES_GEARS, WORKER_LIMIT_GEARS_REWARD)
	FloatingText.spawn(
		get_parent(),
		global_position + Vector2(0.0, LIMIT_TEXT_OFFSET_Y),
		LIMIT_TEXT,
		LIMIT_TEXT_COLOR
	)


## Спавн рабочего на месте выжившего. Добавляем в тот же родительский узел,
## что и остальные рабочие (get_parent(), обычно Main), и только после входа
## в дерево выставляем мировую позицию. Добавляем отложенно: мы внутри сигнала физики.
func _spawn_worker() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var worker: Node = worker_scene.instantiate()
	if not worker is Node2D:
		push_warning("RescuableSurvivor: worker_scene должна быть Node2D.")
		worker.free()
		return
	var spawn_pos: Vector2 = global_position
	parent.add_child.call_deferred(worker)
	# set_deferred выполнится после add_child.call_deferred (FIFO), когда рабочий уже в дереве.
	(worker as Node2D).set_deferred("global_position", spawn_pos)
