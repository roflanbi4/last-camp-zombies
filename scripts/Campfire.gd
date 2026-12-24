class_name Campfire
extends StaticBody2D
## Главный объект обороны в центре лагеря — «костёр».
##
## Физический слой: 1 (World) — задаётся в коде.
## Группа: "campfire" (добавляется в _ready).
## Хранит HP, уведомляет UI сигналами hp_changed / campfire_destroyed,
## принимает урон через take_damage() и лечится через heal().
## Отклик на удар — лёгкое мигание (modulate) и тряска дочернего узла
## "Visual" через Tween (без шейдеров, для веб-сборки).

## Слой 1 = World => битовое значение 1.
const WORLD_LAYER_BIT: int = 1
const CAMPFIRE_GROUP: String = "campfire"

## Параметры визуального отклика на урон: короткая ярко-белая вспышка
## (как у зомби, 0.08 с через Tween) + лёгкая тряска визуала.
const HIT_FLASH_COLOR: Color = Color(2.2, 2.2, 2.2)
const HIT_FLASH_TIME: float = 0.08
const SHAKE_OFFSET: float = 3.0
const SHAKE_STEP_TIME: float = 0.05
const DESTROY_FADE_COLOR: Color = Color(0.35, 0.30, 0.30, 0.8)
const DESTROY_FADE_TIME: float = 0.3

## Живая пульсация огня: скорость (рад/с), амплитуда масштаба и яркости.
const PULSE_SPEED: float = 6.0
const PULSE_SCALE_AMOUNT: float = 0.05
const PULSE_BRIGHTNESS: float = 0.12
## Тёплый оранжевый ореол света вокруг костра (PointLight2D, аддитивный).
const HALO_COLOR: Color = Color(1.0, 0.55, 0.18, 1.0)
const HALO_ENERGY: float = 1.35
## Текстура света 128x128: плавный радиальный градиент до самого края.
const HALO_TEXTURE_SIZE: int = 128
## Точки градиента [offset, alpha]: мягкое затухание, alpha = 0 на границе —
## ночью нет резкой круглой «ступеньки» по краю ореола.
const HALO_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.22, 0.86],
	[0.45, 0.60],
	[0.68, 0.30],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Масштаб текстуры света: радиус ореола = HALO_TEXTURE_SIZE * scale / 2.
const HALO_TEXTURE_SCALE: float = 2.0
## Искры от костра: оранжевые частицы, летящие вверх (CPUParticles2D).
const SPARK_TEXTURE_PATH: String = "res://assets/sprites/particle_spark.png"
const SPARK_AMOUNT: int = 14
const SPARK_LIFETIME: float = 1.6
const SPARK_PREPROCESS: float = 1.0
const SPARK_EMISSION_RADIUS: float = 6.0
const SPARK_SPREAD_DEG: float = 26.0
const SPARK_VELOCITY_MIN: float = 14.0
const SPARK_VELOCITY_MAX: float = 36.0
## Лёгкая отрицательная гравитация: искры продолжают дрейфовать вверх.
const SPARK_GRAVITY: Vector2 = Vector2(0.0, -22.0)
const SPARK_SCALE_MIN: float = 1.5
const SPARK_SCALE_MAX: float = 3.0
const SPARK_OFFSET: Vector2 = Vector2(0.0, -6.0)
## Градиент цвета искры: жёлто-оранжевая -> красная -> прозрачная.
const SPARK_RAMP_OFFSETS: Array[float] = [0.0, 0.4, 0.75, 1.0]
const SPARK_RAMP_COLORS: Array[Color] = [
	Color(1.0, 0.85, 0.35, 1.0),
	Color(1.0, 0.55, 0.15, 0.95),
	Color(0.85, 0.25, 0.08, 0.60),
	Color(0.30, 0.10, 0.05, 0.0),
]
## Вытоптанная площадка лагеря под костром (рисуется программно, без .tscn).
## z_index = -50: выше фона земли (-100), но ниже объектов базы.
const GROUND_PATCH_Z_INDEX: int = -50
const GROUND_PATCH_RADIUS: float = 230.0
const GROUND_PATCH_SEGMENTS: int = 40
## Три концентрических кольца тёплого коричневого цвета с мягкой прозрачностью
## и неровным органичным краем — вытоптанная поляна вокруг костра (радиус 230 px).
const GROUND_PATCH_RINGS: Array = [
	{"radius": GROUND_PATCH_RADIUS, "color": Color(0.33, 0.25, 0.17, 0.16)},
	{"radius": 185.0, "color": Color(0.37, 0.28, 0.19, 0.22)},
	{"radius": 140.0, "color": Color(0.42, 0.32, 0.21, 0.30)},
]

## Максимальный запас прочности костра.
@export var max_hp: int = 500

## Текущий запас прочности (инициализируется в _ready из max_hp).
var current_hp: int = 0

## Сигнал об изменении HP (для полосы здоровья костра в HUD).
signal hp_changed(current_hp: int, max_hp: int)
## Сигнал о полном разрушении костра (Game Over).
signal campfire_destroyed

var _is_destroyed: bool = false
var _hit_tween: Tween = null
var _base_visual_position: Vector2 = Vector2.ZERO
## Фаза пульсации огня.
var _pulse_time: float = 0.0
## Случайное смещение для органичного края вытоптанной площадки (разное на каждой игре).
var _ground_seed: float = 0.0
## Ореол света вокруг костра (создаётся программно в _ready).
var _halo: PointLight2D = null
## Искры от костра (CPUParticles2D, создаётся программно в _ready).
var _sparks: CPUParticles2D = null

## Необязательный визуальный узел, который трясётся при ударе.
@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D


func _ready() -> void:
	# Строго фиксируем слой 1 (World).
	collision_layer = WORLD_LAYER_BIT
	add_to_group(CAMPFIRE_GROUP)
	# Y-сортировка корневого узла сцены: персонажи и постройки (с z_index = 0)
	# перекрываются по высоте, а плоские наземные объекты (z = -5) всегда под ними.
	if get_parent() is Node2D:
		(get_parent() as Node2D).y_sort_enabled = true
	if _visual != null:
		_base_visual_position = _visual.position
	_build_ground_patch()
	_ground_seed = randf_range(0.0, TAU)
	_build_halo()
	_build_sparks()
	# Мета-бонус HP из GameManager (campfire_hp_lvl) применяется к забегу.
	max_hp += int(GameManager.get_modifier("campfire_hp_bonus", 0))
	current_hp = max_hp
	# Первый hp_changed шлём отложенно: HUD главной сцены успевает подключиться
	# к сигналу в своём _ready (он выполняется после _ready этого узла).
	_announce_hp.call_deferred()


## Живая пульсация огня: масштаб/яркость визуала и энергия ореола по sin().
func _process(delta: float) -> void:
	if _is_destroyed:
		return
	_pulse_time += delta
	var wave: float = sin(_pulse_time * PULSE_SPEED)
	if _visual != null:
		var scale_factor: float = 1.0 + wave * PULSE_SCALE_AMOUNT
		_visual.scale = Vector2(scale_factor, scale_factor)
		# Тёплое «дыхание» яркости: чуть желтее на пике, чуть краснее в спаде.
		var heat: float = wave * 0.5 + 0.5
		_visual.modulate = Color(1.0, 0.90 + 0.10 * heat, 0.80 + 0.20 * heat)
	if _halo != null:
		_halo.energy = HALO_ENERGY + wave * PULSE_BRIGHTNESS


## Создаёт тёплый оранжевый ореол света вокруг костра (радиальный градиент).
## GradientTexture2D + PointLight2D в режиме ADD — без шейдеров, дружелюбно к вебу.
func _build_halo() -> void:
	if _halo != null and is_instance_valid(_halo):
		return
	if has_node("Halo"):
		_halo = get_node("Halo") as PointLight2D
		if _halo != null:
			return
	var gradient: Gradient = _make_alpha_gradient(HALO_GRADIENT_STOPS)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = HALO_TEXTURE_SIZE
	texture.height = HALO_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_halo = PointLight2D.new()
	_halo.name = "Halo"
	_halo.texture = texture
	_halo.color = HALO_COLOR
	_halo.energy = HALO_ENERGY
	_halo.texture_scale = HALO_TEXTURE_SCALE
	_halo.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_halo)


## Создаёт CPUParticles2D с оранжевыми искрами, летящими вверх от костра.
func _build_sparks() -> void:
	if _sparks != null and is_instance_valid(_sparks):
		return
	if has_node("Sparks"):
		_sparks = get_node("Sparks") as CPUParticles2D
		if _sparks != null:
			return
	_sparks = CPUParticles2D.new()
	_sparks.name = "Sparks"
	_sparks.texture = load(SPARK_TEXTURE_PATH) as Texture2D
	_sparks.amount = SPARK_AMOUNT
	_sparks.lifetime = SPARK_LIFETIME
	_sparks.one_shot = false
	_sparks.preprocess = SPARK_PREPROCESS
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = SPARK_EMISSION_RADIUS
	_sparks.direction = Vector2(0.0, -1.0)
	_sparks.spread = SPARK_SPREAD_DEG
	_sparks.gravity = SPARK_GRAVITY
	_sparks.initial_velocity_min = SPARK_VELOCITY_MIN
	_sparks.initial_velocity_max = SPARK_VELOCITY_MAX
	_sparks.scale_amount_min = SPARK_SCALE_MIN
	_sparks.scale_amount_max = SPARK_SCALE_MAX
	_sparks.color = Color.WHITE
	_sparks.color_ramp = _make_gradient(SPARK_RAMP_OFFSETS, SPARK_RAMP_COLORS)
	_sparks.position = SPARK_OFFSET
	_sparks.z_index = 2
	add_child(_sparks)


## Радиальный градиент белого цвета по точкам [offset, alpha] (alpha = 0 на краю).
func _make_alpha_gradient(stops: Array) -> Gradient:
	var offsets: Array[float] = []
	var colors: Array[Color] = []
	for stop in stops:
		var data: Array = stop as Array
		offsets.append(float(data[0]))
		colors.append(Color(1.0, 1.0, 1.0, float(data[1])))
	return _make_gradient(offsets, colors)


## Строит Gradient по смещениям и цветам: крайние точки задаются явно,
## промежуточные добавляются через add_point (без рассинхрона массивов).
func _make_gradient(offsets: Array[float], colors: Array[Color]) -> Gradient:
	var gradient: Gradient = Gradient.new()
	var count: int = mini(offsets.size(), colors.size())
	if count <= 0:
		return gradient
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[count - 1])
	for i in range(1, count - 1):
		gradient.add_point(offsets[i], colors[i])
	return gradient


## Создаёт под костром круглую вытоптанную площадку (три концентрических Polygon2D),
## чтобы территория базы визуально отделялась от тёмного леса вокруг.
## Кладётся в родителя (а не в сам костёр), чтобы вспышка/затемнение костра её не красили.
func _build_ground_patch() -> void:
	if has_node("TrampledGround"):
		return
	var patch: Node2D = Node2D.new()
	patch.name = "TrampledGround"
	patch.z_index = GROUND_PATCH_Z_INDEX
	for ring in GROUND_PATCH_RINGS:
		var data: Dictionary = ring as Dictionary
		var circle: Polygon2D = Polygon2D.new()
		circle.polygon = _make_organic_points(float(data["radius"]))
		circle.color = data["color"] as Color
		patch.add_child(circle)
	patch.position = position
	if get_parent() != null:
		# Родитель в _ready ещё занят настройкой детей — добавляем отложенно.
		get_parent().add_child.call_deferred(patch)
	else:
		add_child(patch)


func _make_organic_points(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in GROUND_PATCH_SEGMENTS:
		var angle: float = TAU * float(i) / float(GROUND_PATCH_SEGMENTS)
		# Нервный органичный край: смещение вершин по комбинации синусов (процедурный шум без текстур).
		var noise: float = sin(angle * 7.0 + _ground_seed) * 0.12
		noise += cos(angle * 13.0 + _ground_seed * 0.7) * 0.08
		noise += sin(angle * 3.0 + _ground_seed * 1.3) * 0.05
		var r: float = radius * (1.0 + noise)
		points.append(Vector2.RIGHT.rotated(angle) * r)
	return points


## Применяет урон. Значения <= 0 и повторный урон после разрушения игнорируются.
func take_damage(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	current_hp = maxi(current_hp - amount, 0)
	_play_hit_feedback()
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0:
		_destroy()


## Восстанавливает прочность (например, Мастерская / апгрейды). Не выше max_hp.
func heal(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	if current_hp >= max_hp:
		return
	current_hp = mini(current_hp + amount, max_hp)
	hp_changed.emit(current_hp, max_hp)


## Текущее HP (для HUD / внешних систем).
func get_hp() -> int:
	return current_hp


## Максимальное HP.
func get_max_hp() -> int:
	return max_hp


## Доля здоровья от максимума (0.0..1.0) для прогресс-бара.
func get_hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(current_hp) / float(max_hp)


func is_destroyed() -> bool:
	return _is_destroyed


## Воскрешение после разрушения (второй шанс за рекламу). ratio: доля max_hp (0.0..1.0).
func revive(ratio: float) -> void:
	_is_destroyed = false
	current_hp = maxi(roundi(float(max_hp) * clampf(ratio, 0.0, 1.0)), 1)
	modulate = Color.WHITE
	hp_changed.emit(current_hp, max_hp)


## Ярко-белая вспышка (0.08 с) и лёгкая тряска визуала при ударе (Tween, без шейдеров).
func _play_hit_feedback() -> void:
	if not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	modulate = HIT_FLASH_COLOR
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "modulate", Color.WHITE, HIT_FLASH_TIME)
	# Трясём только визуал: позицию StaticBody2D не трогаем (коллизия фиксирована).
	if _visual != null:
		_visual.position = _base_visual_position
		_hit_tween.parallel().tween_property(
			_visual, "position", _base_visual_position + Vector2(SHAKE_OFFSET, 0.0), SHAKE_STEP_TIME
		)
		_hit_tween.tween_property(
			_visual, "position", _base_visual_position - Vector2(SHAKE_OFFSET, 0.0), SHAKE_STEP_TIME
		)
		_hit_tween.tween_property(_visual, "position", _base_visual_position, SHAKE_STEP_TIME)


func _destroy() -> void:
	_is_destroyed = true
	campfire_destroyed.emit()
	if not is_inside_tree():
		return
	# Гасим вспышку урона, чтобы её Tween не спорил с затемнением разрушения.
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	if _sparks != null and is_instance_valid(_sparks):
		_sparks.emitting = false
	# Мягкое затемнение как фидбек разрушения.
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", DESTROY_FADE_COLOR, DESTROY_FADE_TIME)


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)
