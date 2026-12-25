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

## Уровень турели (1 — базовая). На 3-м уровне турель эволюционирует:
## пулемёт бьёт двойным веером, огнемёт получает широкий ярко-голубой конус.
var level: int = 1

## Уровень эволюции турели.
const EVOLUTION_LEVEL: int = 3
## Полуугол разброса сдвоенного залпа пулемёта (вокруг оси прицела), градусы.
const DOUBLE_SHOT_SPREAD_DEG: float = 7.0
## Множитель полуугла конуса огнемёта на 3-м уровне (широкое пламя).
const EVOLVED_CONE_HALF_ANGLE_MULT: float = 1.5
## Цвет пламени огнемёта на 3-м уровне (ярко-голубое пламя).
const EVOLVED_FLAME_CONE_COLOR: Color = Color(0.35, 0.75, 1.0, 0.55)

## Визуал струи огня: полупрозрачный оранжевый конус перед дулом.
const FLAME_CONE_COLOR: Color = Color(1.0, 0.52, 0.1, 0.45)
## Время жизни конуса огня (фейд через Tween), сек.
const FLAME_CONE_FADE_TIME: float = 0.15
## Количество сегментов дуги конуса (чем больше — тем плавнее край).
const FLAME_CONE_SEGMENTS: int = 8
## Базовый угол «покоя» башни (ствол смотрит вверх, как в спрайте).
const BASE_AIM_ANGLE: float = -PI * 0.5
## Сканирование без цели: полуразмах сектора (радианы) и скорость качелей.
const SCAN_HALF_ANGLE: float = deg_to_rad(35.0)
const SCAN_SPEED: float = 1.6
## Плавность доворота на цель (lerp_angle, доля за кадр при 60 FPS).
const AIM_LERP_SPEED: float = 12.0
## Откат ствола при выстреле: дистанция назад, время отката и возврата, сек.
const RECOIL_DISTANCE: float = 4.0
const RECOIL_BACK_TIME: float = 0.05
const RECOIL_RETURN_TIME: float = 0.12
## Громкость звуков стрельбы турели, дБ.
const MACHINEGUN_SOUND_DB: float = -10.0
const FLAME_SOUND_DB: float = -14.0
## Короткая яркая вспышка света у дула при выстреле (PointLight2D, 0.06 сек).
const MUZZLE_LIGHT_COLOR: Color = Color(1.0, 0.82, 0.45, 1.0)
const MUZZLE_LIGHT_ENERGY: float = 2.0
const MUZZLE_LIGHT_TIME: float = 0.06
const MUZZLE_LIGHT_TEXTURE_SIZE: int = 64
## Масштаб текстуры вспышки: радиус света = MUZZLE_LIGHT_TEXTURE_SIZE * scale / 2.
const MUZZLE_LIGHT_TEXTURE_SCALE: float = 0.9
## Смещение вспышки от центра турели вдоль прицела (если нет узла "Muzzle").
const MUZZLE_LIGHT_OFFSET: float = 18.0
## Точки радиального градиента вспышки [offset, alpha]: плавное затухание к краю.
const MUZZLE_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.3, 0.75],
	[0.6, 0.35],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Постоянная подсветка построенной турели (PointLight2D, радиус ~45 px):
## тёплый оранжевый для пулемёта, голубовато-синий для огнемёта.
const BODY_LIGHT_TEXTURE_SIZE: int = 64
const BODY_LIGHT_TEXTURE_SCALE: float = 1.4
const BODY_LIGHT_ENERGY: float = 0.80
const BODY_LIGHT_OFFSET: Vector2 = Vector2(0.0, -4.0)
const MACHINEGUN_LIGHT_COLOR: Color = Color(1.0, 0.55, 0.20, 1.0)
const FLAMETHROWER_LIGHT_COLOR: Color = Color(0.35, 0.65, 1.0, 1.0)
const BODY_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.35, 0.70],
	[0.65, 0.32],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Гильзы пулемёта: жёлтый пиксель 2x1, вылетает вбок, падает на землю
## и плавно исчезает через SHELL_LIFETIME (2 сек).
const SHELL_SIZE: Vector2 = Vector2(2.0, 1.0)
const SHELL_COLOR: Color = Color(0.96, 0.82, 0.28, 1.0)
const SHELL_Z_INDEX: int = 4
const SHELL_LIFETIME: float = 2.0
const SHELL_FALL_TIME: float = 0.3
const SHELL_FADE_TIME: float = 0.3
const SHELL_START_FORWARD: float = 6.0
const SHELL_START_SIDE: float = 5.0
const SHELL_EJECT_DISTANCE: float = 13.0
const SHELL_DROP_DISTANCE: float = 9.0
const SHELL_SPIN_ANGLE: float = 2.2

var _fire_timer: Timer = null
var _target: Node2D = null
## Текущее направление прицеливания (обновляется при виде врага).
var _facing: Vector2 = Vector2.RIGHT.rotated(BASE_AIM_ANGLE)
## Фаза сканирования влево-вправо, когда врагов рядом нет.
var _scan_time: float = 0.0
## Исходная позиция узла "Head" (для отката ствола).
var _head_base_position: Vector2 = Vector2.ZERO
var _recoil_tween: Tween = null
## Вспышка света у дула (создаётся программно в _ready).
var _muzzle_light: PointLight2D = null
var _muzzle_light_tween: Tween = null
## Постоянная подсветка турели (создаётся программно в _ready).
var _body_light: PointLight2D = null

@onready var _head: Node2D = get_node_or_null("Head") as Node2D
@onready var _muzzle: Node2D = get_node_or_null("Muzzle") as Node2D


func _ready() -> void:
	_fire_timer = _setup_fire_timer()
	_build_muzzle_light()
	_build_body_light()
	if _head != null:
		_head_base_position = _head.position
		_head.rotation = BASE_AIM_ANGLE


func _physics_process(delta: float) -> void:
	_target = _find_nearest_enemy()
	if _target == null:
		# Нет врагов — башня плавно сканирует сектор влево-вправо.
		_scan_time += delta
		var scan_angle: float = BASE_AIM_ANGLE + sin(_scan_time * SCAN_SPEED) * SCAN_HALF_ANGLE
		_facing = Vector2.RIGHT.rotated(scan_angle)
		_aim_head_smooth(scan_angle, delta)
		return
	# Цель есть — плавно доворачиваем ствол на неё.
	_facing = (_target.global_position - global_position).normalized()
	_aim_head_smooth(_facing.angle(), delta)


## Плавный доворот "Head" к целевому углу через lerp_angle (без рывков).
func _aim_head_smooth(target_angle: float, delta: float) -> void:
	if _head != null:
		_head.rotation = lerp_angle(_head.rotation, target_angle, clampf(AIM_LERP_SPEED * delta, 0.0, 1.0))


## Поворачивает узел "Head" в сторону цели (если он есть).
func _aim_head(dir: Vector2) -> void:
	if _head != null:
		_head.rotation = dir.angle()


## Короткий откат ствола назад при выстреле (Tween по позиции "Head").
func _play_recoil() -> void:
	if _head == null or not is_inside_tree():
		return
	if _recoil_tween != null and _recoil_tween.is_valid():
		_recoil_tween.kill()
	var dir: Vector2 = _facing.normalized() if _facing.length_squared() > 0.0001 else Vector2.UP
	var recoil_pos: Vector2 = _head_base_position - dir * RECOIL_DISTANCE
	_head.position = _head_base_position
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(_head, "position", recoil_pos, RECOIL_BACK_TIME)
	_recoil_tween.tween_property(_head, "position", _head_base_position, RECOIL_RETURN_TIME)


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



## true, если турель прокачана до 3-го уровня и эволюционировала.
func is_evolved() -> bool:
	return level >= EVOLUTION_LEVEL


## Пулемёт: спавнит снаряд в сторону прицела. На 3-м уровне — сдвоенный залп
## двумя пулями веером с небольшим разбросом угла вокруг оси прицела.
func _fire_machinegun() -> void:
	if bullet_scene == null:
		push_warning("Turret: bullet_scene не назначена для пулемёта.")
		return
	if is_evolved():
		var half_spread: float = deg_to_rad(DOUBLE_SHOT_SPREAD_DEG) * 0.5
		_spawn_machinegun_bullet(_facing.rotated(-half_spread))
		_spawn_machinegun_bullet(_facing.rotated(half_spread))
	else:
		_spawn_machinegun_bullet(_facing)
	SoundManager.play("shoot", MACHINEGUN_SOUND_DB)
	_play_muzzle_flash()
	_play_recoil()
	_spawn_shell_casing()


## Спавнит один снаряд пулемёта, летящий в направлении dir.
func _spawn_machinegun_bullet(dir: Vector2) -> void:
	var instance: Node = bullet_scene.instantiate()
	_spawn_bullet_parent().add_child(instance)
	if instance is Node2D:
		(instance as Node2D).global_position = global_position
	if instance is Bullet:
		var bullet: Bullet = instance as Bullet
		bullet.launch(dir, _get_effective_damage())
		# «Зажигательные патроны»: пули пулемёта поджигают зомби.
		if bool(GameManager.get_modifier("incendiary_ammo", false)):
			bullet.set_ignite(true)


## Полуугол конуса огнемёта с учётом эволюции (на 3-м уровне — шире).
func _get_effective_cone_half_angle_deg() -> float:
	if is_evolved():
		return cone_half_angle_deg * EVOLVED_CONE_HALF_ANGLE_MULT
	return cone_half_angle_deg


## Огнемёт: наносит урон всем врагам в конусе перед стволом в радиусе атаки.
## Направление конуса берётся от актуальной цели, чтобы не использовать стейл _facing.
func _fire_flamethrower() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var aim: Vector2 = (_target.global_position - global_position)
	if aim.length_squared() > 0.0001:
		_facing = aim.normalized()
	_aim_head(_facing)
	_spawn_flame_cone()
	SoundManager.play("flame", FLAME_SOUND_DB)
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
	_play_recoil()


## Спавнит временный полупрозрачный оранжевый конус перед дулом и гасит его
## через FLAME_CONE_FADE_TIME (Tween). Без шейдеров — безопасно для веба.
func _spawn_flame_cone() -> void:
	if not is_inside_tree():
		return
	var origin: Vector2 = global_position
	if _muzzle != null and is_instance_valid(_muzzle):
		origin = _muzzle.global_position
	var cone: Polygon2D = Polygon2D.new()
	cone.name = "FlameCone"
	cone.color = EVOLVED_FLAME_CONE_COLOR if is_evolved() else FLAME_CONE_COLOR
	cone.polygon = _build_cone_points(attack_range, _get_effective_cone_half_angle_deg())
	cone.z_index = 1
	_spawn_bullet_parent().add_child(cone)
	cone.global_position = origin
	cone.global_rotation = _facing.angle()
	var tween: Tween = cone.create_tween()
	tween.tween_property(cone, "modulate:a", 0.0, FLAME_CONE_FADE_TIME)
	tween.tween_callback(cone.queue_free)


## Точки конуса в локальных координатах: вершина в (0,0), дуга радиуса radius
## от -half_angle до +half_angle вокруг оси +X (ось повёрнута toward _facing).
func _build_cone_points(radius: float, half_angle_deg: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	points.append(Vector2.ZERO)
	var half: float = deg_to_rad(half_angle_deg)
	for i in FLAME_CONE_SEGMENTS + 1:
		var angle: float = lerpf(-half, half, float(i) / float(FLAME_CONE_SEGMENTS))
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


## Проверка попадания врага в конус огнемёта: радиус + угол относительно _facing.
## Враг вплотную (внутри 1 px) считается попавшим всегда.
func _is_in_flame_cone(to_enemy: Vector2, range_sq: float) -> bool:
	var dist_sq: float = to_enemy.length_squared()
	if dist_sq > range_sq:
		return false
	if dist_sq <= 1.0:
		return true
	var cos_limit: float = cos(deg_to_rad(_get_effective_cone_half_angle_deg()))
	return _facing.dot(to_enemy / sqrt(dist_sq)) >= cos_limit


## Куда спавнить снаряд: в родителя турели (общий слой уровня), а не в саму турель.
func _spawn_bullet_parent() -> Node:
	var parent: Node = get_parent()
	return parent if parent != null else self


## Короткая вспышка у дула: масштаб узла "Muzzle" (если есть) и яркий
## PointLight2D на 0.06 сек, чтобы выстрелы подсвечивали зомби ночью.
func _play_muzzle_flash() -> void:
	_play_muzzle_light()
	if _muzzle == null or not is_inside_tree():
		return
	var base_scale: Vector2 = _muzzle.scale
	_muzzle.scale = base_scale * 1.4
	var tween: Tween = create_tween()
	tween.tween_property(_muzzle, "scale", base_scale, 0.08)


## Создаёт PointLight2D вспышки дула (радиальный градиент, аддитивный режим).
func _build_muzzle_light() -> void:
	if _muzzle_light != null and is_instance_valid(_muzzle_light):
		return
	if has_node("MuzzleLight"):
		_muzzle_light = get_node("MuzzleLight") as PointLight2D
		if _muzzle_light != null:
			return
	_muzzle_light = PointLight2D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.texture = _make_radial_light_texture(MUZZLE_LIGHT_TEXTURE_SIZE, MUZZLE_LIGHT_GRADIENT_STOPS)
	_muzzle_light.color = MUZZLE_LIGHT_COLOR
	_muzzle_light.energy = 0.0
	_muzzle_light.texture_scale = MUZZLE_LIGHT_TEXTURE_SCALE
	_muzzle_light.blend_mode = Light2D.BLEND_MODE_ADD
	_muzzle_light.enabled = false
	add_child(_muzzle_light)


## Создаёт постоянную подсветку турели (PointLight2D, радиус ~45 px):
## тёплый оранжевый для пулемёта, голубовато-синий для огнемёта.
func _build_body_light() -> void:
	if _body_light != null and is_instance_valid(_body_light):
		return
	if has_node("BodyLight"):
		_body_light = get_node("BodyLight") as PointLight2D
		if _body_light != null:
			return
	_body_light = PointLight2D.new()
	_body_light.name = "BodyLight"
	_body_light.texture = _make_radial_light_texture(BODY_LIGHT_TEXTURE_SIZE, BODY_LIGHT_GRADIENT_STOPS)
	_body_light.color = FLAMETHROWER_LIGHT_COLOR if turret_type == "flamethrower" else MACHINEGUN_LIGHT_COLOR
	_body_light.energy = BODY_LIGHT_ENERGY
	_body_light.texture_scale = BODY_LIGHT_TEXTURE_SCALE
	_body_light.blend_mode = Light2D.BLEND_MODE_ADD
	_body_light.position = BODY_LIGHT_OFFSET
	add_child(_body_light)


## Радиальная текстура света (белый градиент по точкам [offset, alpha], alpha = 0 на краю).
func _make_radial_light_texture(size: int, stops: Array) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	for stop in stops:
		var data: Array = stop as Array
		var offset: float = float(data[0])
		if offset <= 0.0 or offset >= 1.0:
			continue
		gradient.add_point(offset, Color(1.0, 1.0, 1.0, float(data[1])))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = size
	texture.height = size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Спавнит жёлтую пиксельную гильзу (ColorRect 2x1), вылетающую вбок от ствола:
## падает на землю (Tween) и плавно исчезает через SHELL_LIFETIME (2 сек).
func _spawn_shell_casing() -> void:
	if not is_inside_tree():
		return
	var casing_parent: Node = _spawn_bullet_parent()
	if casing_parent == null:
		return
	var dir: Vector2 = _facing.normalized() if _facing.length_squared() > 0.0001 else Vector2.UP
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var perp: Vector2 = dir.orthogonal() * side
	var start_pos: Vector2 = global_position + dir * SHELL_START_FORWARD + perp * SHELL_START_SIDE
	var casing: ColorRect = ColorRect.new()
	casing.name = "ShellCasing"
	casing.color = SHELL_COLOR
	casing.size = SHELL_SIZE
	casing.pivot_offset = SHELL_SIZE * 0.5
	casing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	casing.z_index = SHELL_Z_INDEX
	casing_parent.add_child(casing)
	casing.global_position = start_pos
	var ground_pos: Vector2 = start_pos + perp * SHELL_EJECT_DISTANCE + Vector2(0.0, SHELL_DROP_DISTANCE)
	var tween: Tween = casing.create_tween()
	tween.set_parallel(true)
	tween.tween_property(casing, "global_position", ground_pos, SHELL_FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(casing, "rotation", SHELL_SPIN_ANGLE * side, SHELL_FALL_TIME)
	tween.set_parallel(false)
	tween.tween_interval(maxf(SHELL_LIFETIME - SHELL_FALL_TIME - SHELL_FADE_TIME, 0.0))
	tween.tween_property(casing, "modulate:a", 0.0, SHELL_FADE_TIME)
	tween.tween_callback(casing.queue_free)


## Вспыхивает светом у дула на MUZZLE_LIGHT_TIME и плавно гасит его.
func _play_muzzle_light() -> void:
	if _muzzle_light == null or not is_instance_valid(_muzzle_light) or not is_inside_tree():
		return
	var dir: Vector2 = _facing.normalized() if _facing.length_squared() > 0.0001 else Vector2.UP
	var origin: Vector2 = global_position + dir * MUZZLE_LIGHT_OFFSET
	if _muzzle != null and is_instance_valid(_muzzle):
		origin = _muzzle.global_position
	_muzzle_light.global_position = origin
	if _muzzle_light_tween != null and _muzzle_light_tween.is_valid():
		_muzzle_light_tween.kill()
	_muzzle_light.enabled = true
	_muzzle_light.energy = MUZZLE_LIGHT_ENERGY
	_muzzle_light_tween = create_tween()
	_muzzle_light_tween.tween_property(_muzzle_light, "energy", 0.0, MUZZLE_LIGHT_TIME)
	_muzzle_light_tween.tween_callback(_on_muzzle_light_finished)


## Гасит PointLight2D после завершения короткой вспышки.
func _on_muzzle_light_finished() -> void:
	if _muzzle_light != null and is_instance_valid(_muzzle_light):
		_muzzle_light.enabled = false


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
