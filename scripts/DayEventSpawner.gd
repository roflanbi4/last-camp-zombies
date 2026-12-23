class_name DayEventSpawner
extends Node2D
## Дневные события на краю карты: ящик с охраной или выживший.
##
## На day_started(wave) удаляет нерешённые события прошлого дня и спавнит новое
## на расстоянии SPAWN_RADIUS_MIN..SPAWN_RADIUS_MAX от костра. Ящик (LootCrate)
## сопровождают 2–3 неподвижных охранника Zombie: они на слое 4 (Enemies) и в
## группе "enemies", поэтому по ним попадают автострельба и граната игрока
## (и они блокируют открытие ящика, пока живы). При night_started все дневные
## события и их охрана удаляются — ночью на карте только волна WaveSpawner.

const CAMPFIRE_GROUP: String = "campfire"
const ENEMIES_GROUP: String = "enemies"
## Слой 4 = Enemies => битовое значение 8 (пули и граната игрока бьют этот слой).
const ZOMBIE_ENEMIES_LAYER_BIT: int = 8
const ZOMBIE_TYPE_ESCORT: String = "walker"
const SPAWN_RADIUS_MIN: float = 450.0
const SPAWN_RADIUS_MAX: float = 550.0
const ESCORT_OFFSET_MIN: float = 50.0
const ESCORT_OFFSET_MAX: float = 80.0
const ESCORT_COUNT_MIN: int = 2
const ESCORT_COUNT_MAX: int = 3
## Шанс, что событием будет ящик (иначе — выживший).
const CRATE_CHANCE: float = 0.5

## Сцена ящика (LootCrate.tscn).
@export var loot_crate_scene: PackedScene = null
## Сцена выжившего (RescuableSurvivor.tscn).
@export var survivor_scene: PackedScene = null
## Сцена зомби (Zombie.tscn) для охраны ящика.
@export var zombie_scene: PackedScene = null

var _event_nodes: Array[Node2D] = []
var _sleeping_zombies: Array[Zombie] = []


func _ready() -> void:
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)
	if not DayNightManager.night_started.is_connected(_on_night_started):
		DayNightManager.night_started.connect(_on_night_started)


func _on_day_started(_wave: int) -> void:
	_clear_previous_events()
	_spawn_event()


## Ночь: удаляем оставшиеся дневные события (ящик/выжившего) и их охрану,
## чтобы на карте ночью остались только атакующие зомби ночной волны.
func _on_night_started(_wave: int) -> void:
	_clear_previous_events()


func _clear_previous_events() -> void:
	for node in _event_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_event_nodes.clear()
	for zombie in _sleeping_zombies:
		if is_instance_valid(zombie):
			# Сразу убираем из группы врагов, чтобы подсчёт живых врагов
			# (DayNightManager) не ждал отложенного queue_free.
			zombie.remove_from_group(ENEMIES_GROUP)
			zombie.queue_free()
	_sleeping_zombies.clear()


func _spawn_event() -> void:
	if loot_crate_scene == null and survivor_scene == null:
		push_warning("DayEventSpawner: не назначены ни loot_crate_scene, ни survivor_scene.")
		return
	var center: Vector2 = _resolve_center()
	var angle: float = randf() * TAU
	var distance: float = randf_range(SPAWN_RADIUS_MIN, SPAWN_RADIUS_MAX)
	var pos: Vector2 = center + Vector2.RIGHT.rotated(angle) * distance

	var spawn_crate: bool = randf() < CRATE_CHANCE
	if loot_crate_scene == null:
		spawn_crate = false
	elif survivor_scene == null:
		spawn_crate = true

	if spawn_crate:
		_spawn_crate(pos)
	else:
		_spawn_survivor(pos)


func _spawn_crate(pos: Vector2) -> void:
	var crate: Node = loot_crate_scene.instantiate()
	if not crate is Node2D:
		push_warning("DayEventSpawner: loot_crate_scene должна быть Node2D.")
		return
	var container: Node = _spawn_container()
	container.add_child(crate)
	(crate as Node2D).global_position = pos
	_event_nodes.append(crate as Node2D)
	_spawn_escort(pos)


func _spawn_survivor(pos: Vector2) -> void:
	var survivor: Node = survivor_scene.instantiate()
	if not survivor is Node2D:
		push_warning("DayEventSpawner: survivor_scene должна быть Node2D.")
		return
	_spawn_container().add_child(survivor)
	(survivor as Node2D).global_position = pos
	_event_nodes.append(survivor as Node2D)


## Охрана: 2–3 спящих зомби вокруг ящика.
func _spawn_escort(center: Vector2) -> void:
	if zombie_scene == null:
		return
	var count: int = randi_range(ESCORT_COUNT_MIN, ESCORT_COUNT_MAX)
	for _i in count:
		var zombie_node: Node = zombie_scene.instantiate()
		if not zombie_node is Zombie:
			push_warning("DayEventSpawner: zombie_scene не является Zombie.")
			return
		var zombie: Zombie = zombie_node as Zombie
		zombie.configure(ZOMBIE_TYPE_ESCORT, DayNightManager.current_wave)
		_spawn_container().add_child(zombie)
		var offset: Vector2 = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(ESCORT_OFFSET_MIN, ESCORT_OFFSET_MAX)
		zombie.global_position = center + offset
		# Охранник должен быть уязвим для автострельбы и гранаты игрока:
		# слой 4 (Enemies) + группа "enemies". Режим охранника: стоит на посту
		# (своей точке спавна), пока игрок дальше 180 px; при подходе игрока
		# бежит за ним и атакует; при отходе дальше 280 px или смерти игрока
		# возвращается на пост. Ночью (или после гибели) охранник удаляется.
		zombie.collision_layer = ZOMBIE_ENEMIES_LAYER_BIT
		zombie.set_guard_mode(zombie.global_position)
		if not zombie.is_in_group(ENEMIES_GROUP):
			zombie.add_to_group(ENEMIES_GROUP)
		_sleeping_zombies.append(zombie)


## Центр — костёр (группа "campfire"), иначе позиция самого спавнера.
func _resolve_center() -> Vector2:
	var node: Node = get_tree().get_first_node_in_group(CAMPFIRE_GROUP)
	if node is Node2D:
		return (node as Node2D).global_position
	return global_position


## Куда добавлять события: в родителя спавнера (общий слой уровня).
func _spawn_container() -> Node:
	var parent: Node = get_parent()
	return parent if parent != null else self
