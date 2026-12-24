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
	if not GameManager.spend_resources(rescue_wood_cost, 0):
		return
	_rescued = true
	_spawn_worker()
	queue_free()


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
