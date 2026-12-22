class_name Turret
extends Node2D
## Универсальная турель для пулемёта и огнемёта.
##
## Тип задаётся @export turret_type: "machinegun" (одиночные пули) или
## "flamethrower" (урон по конусу перед собой всем врагам в радиусе).
## Ищет ближайшего врага из группы "enemies" в радиусе attack_range,
## поворачивает дочерний узел "Head" (если есть) и атакует по Timer.
## Опциональные визуальные узлы: "Head" (ствол/голова) и "Muzzle" (вспышка).

const ENEMIES_GROUP: String = "enemies"

## Тип турели. Значения: "machinegun" | "flamethrower".
@export_enum("machinegun", "flamethrower") var turret_type: String = "machinegun"
## Урон за выстрел (для огнемёта — за одну вспышку на каждого врага в конусе).
@export var damage: int = 15
## Выстрелов в секунду (1.0 = один выстрел в секунду).
@export var fire_rate: float = 1.0
## Дальность поиска и атаки цели, px.
@export var attack_range: float = 250.0
## Сцена снаряда для пулемёта (Bullet.tscn).
@export var bullet_scene: PackedScene = null
## Половина угла конуса огнемёта, градусы (по 30° в каждую сторону от ствола).
@export var cone_half_angle_deg: float = 30.0

var _fire_timer: Timer = null
var _target: Node2D = null
## Текущее направление прицеливания (обновляется при виде врага).
var _facing: Vector2 = Vector2.UP

@onready var _head: Node2D = get_node_or_null("Head") as Node2D
@onready var _muzzle: Node2D = get_node_or_null("Muzzle") as Node2D


func _ready() -> void:
	_fire_timer = _setup_fire_timer()


func _physics_process(_delta: float) -> void:
	_target = _find_nearest_enemy()
	if _target == null:
		return
	_facing = (_target.global_position - global_position).normalized()
	_aim_head(_facing)


## Поворачивает узел "Head" в сторону цели (если он есть).
func _aim_head(dir: Vector2) -> void:
	if _head != null:
		_head.rotation = dir.angle()


func _on_fire_tick() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if global_position.distance_to(_target.global_position) > attack_range:
		return
	if turret_type == "flamethrower":
		_fire_flamethrower()
	else:
		_fire_machinegun()


## Итоговый урон с учётом апгрейдов (GameManager: turret_damage_mult).
func _get_effective_damage() -> int:
	var mult: float = float(GameManager.get_modifier("turret_damage_mult", 1.0))
	return maxi(roundi(float(damage) * mult), 1)



## Пулемёт: спавнит снаряд в сторону прицела.
func _fire_machinegun() -> void:
	if bullet_scene == null:
		push_warning("Turret: bullet_scene не назначена для пулемёта.")
		return
	var instance: Node = bullet_scene.instantiate()
	_spawn_bullet_parent().add_child(instance)
	if instance is Node2D:
		(instance as Node2D).global_position = global_position
	if instance is Bullet:
		(instance as Bullet).launch(_facing, _get_effective_damage())
	_play_muzzle_flash()


## Огнемёт: наносит урон всем врагам в конусе перед стволом в радиусе атаки.
## Направление конуса берётся от актуальной цели, чтобы не использовать стейл _facing.
func _fire_flamethrower() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var aim: Vector2 = (_target.global_position - global_position)
	if aim.length_squared() > 0.0001:
		_facing = aim.normalized()
	_aim_head(_facing)
	var range_sq: float = attack_range * attack_range
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not (node is Node2D):
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var to_enemy: Vector2 = enemy.global_position - global_position
		if not _is_in_flame_cone(to_enemy, range_sq):
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(_get_effective_damage())
	_play_muzzle_flash()


## Проверка попадания врага в конус огнемёта: радиус + угол относительно _facing.
## Враг вплотную (внутри 1 px) считается попавшим всегда.
func _is_in_flame_cone(to_enemy: Vector2, range_sq: float) -> bool:
	var dist_sq: float = to_enemy.length_squared()
	if dist_sq > range_sq:
		return false
	if dist_sq <= 1.0:
		return true
	var cos_limit: float = cos(deg_to_rad(cone_half_angle_deg))
	return _facing.dot(to_enemy / sqrt(dist_sq)) >= cos_limit


## Куда спавнить снаряд: в родителя турели (общий слой уровня), а не в саму турель.
func _spawn_bullet_parent() -> Node:
	var parent: Node = get_parent()
	return parent if parent != null else self


## Короткая вспышка у дула (если есть узел "Muzzle"); без шейдеров.
func _play_muzzle_flash() -> void:
	if _muzzle == null or not is_inside_tree():
		return
	var base_scale: Vector2 = _muzzle.scale
	_muzzle.scale = base_scale * 1.4
	var tween: Tween = create_tween()
	tween.tween_property(_muzzle, "scale", base_scale, 0.08)


## Возвращает ближайшего врага из группы "enemies" в радиусе attack_range.
func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	var range_sq: float = attack_range * attack_range
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy := node as Node2D
		var d: float = global_position.distance_squared_to(enemy.global_position)
		if d <= range_sq and d < best_dist:
			best_dist = d
			best = enemy
	return best


## Возвращает Timer стрельбы с именем "FireTimer" (берёт существующий или создаёт).
func _setup_fire_timer() -> Timer:
	var timer: Timer = get_node_or_null("FireTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "FireTimer"
		add_child(timer)
	timer.wait_time = 1.0 / maxf(fire_rate, 0.01)
	timer.one_shot = false
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_fire_tick):
		timer.timeout.connect(_on_fire_tick)
	return timer
