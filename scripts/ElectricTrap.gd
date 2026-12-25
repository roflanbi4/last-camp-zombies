class_name ElectricTrap
extends Area2D
## Наземная электрическая ловушка перед стенами лагеря.
##
## Маска: слой 4 (Enemies) => бит 8 — реагируем только на зомби.
## Слой коллизии = 0: ловушка только «слушает», сама не блокирует движение.
## Эффекты:
##   * замедляет всех зомби внутри зоны на SLOW_FACTOR (set_slow(0.4));
##   * по Timer бьёт цепной молнией до CHAIN_TARGETS врагов по CHAIN_DAMAGE.
## Опциональный визуальный узел: "Lightning" (Line2D) — рисует разряды.

## Маска: слой 4 = Enemies => битовое значение 8.
const ENEMIES_LAYER_BIT: int = 8
const ENEMIES_GROUP: String = "enemies"

## Доля замедления для зомби внутри зоны (0.4 = -40% скорости).
const SLOW_FACTOR: float = 0.4
## Урон цепной молнии по каждому выбранному врагу.
const CHAIN_DAMAGE: int = 10
## Сколько врагов бьёт одна цепь.
const CHAIN_TARGETS: int = 3
## Интервал цепной молнии, сек.
const CHAIN_INTERVAL: float = 1.5
## «Кислотный дождь» (ночной модификатор): цепная молния бьёт в 1.5 раза чаще.
const ACID_RAIN_RATE_MULTIPLIER: float = 1.5
## Периодичность повторного подтверждения замедления, сек.
const SLOW_REFRESH_TIME: float = 0.5
## Длительность вспышки разряда, сек.
const LIGHTNING_FADE_TIME: float = 0.25
## Временные разряды-линии от центра ловушки к каждому поражённому врагу.
const BOLT_FADE_TIME: float = 0.15
const BOLT_COLOR: Color = Color(0.45, 0.8, 1.0, 0.9)
const BOLT_WIDTH: float = 2.0
## Громкость звука разряда цепной молнии, дБ.
const ZAP_SOUND_DB: float = -12.0
## Цвет полупрозрачной заливки зоны действия ловушки.
const ZONE_FILL_COLOR: Color = Color(0.2, 0.7, 1.0, 0.16)
## Цвет тонкого полупрозрачного контура кольца радиуса действия.
const ZONE_RING_COLOR: Color = Color(0.25, 0.75, 1.0, 0.25)
## Толщина контура кольца зоны действия, px.
const ZONE_RING_WIDTH: float = 1.5
## Число сегментов аппроксимации окружности.
const ZONE_RING_SEGMENTS: int = 32

## Постоянная голубая подсветка ловушки (PointLight2D, радиус ~45 px = 64 * 1.4 / 2).
const TRAP_LIGHT_COLOR: Color = Color(0.3, 0.75, 1.0, 1.0)
const TRAP_LIGHT_ENERGY: float = 0.75
const TRAP_LIGHT_TEXTURE_SIZE: int = 64
const TRAP_LIGHT_TEXTURE_SCALE: float = 1.4
const TRAP_LIGHT_OFFSET: Vector2 = Vector2(0.0, -4.0)
## Точки радиального градиента света [offset, alpha]: плавное затухание к краю.
const TRAP_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.35, 0.70],
	[0.65, 0.32],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Яркая вспышка света в момент разряда: пиковая энергия и время возврата.
const ZAP_FLASH_ENERGY: float = 2.8
## Мелкие искры в момент разряда: текстура, количество, время жизни и разлёт.
const SPARK_TEXTURE_PATH: String = "res://assets/sprites/particle_spark.png"
const ZAP_SPARK_AMOUNT: int = 10
const ZAP_SPARK_LIFETIME: float = 0.35
const ZAP_SPARK_SPEED_MIN: float = 30.0
const ZAP_SPARK_SPEED_MAX: float = 80.0
const ZAP_SPARK_GRAVITY: Vector2 = Vector2(0.0, 60.0)
const ZAP_SPARK_SCALE_MIN: float = 1.0
const ZAP_SPARK_SCALE_MAX: float = 2.2
const ZAP_SPARK_COLOR: Color = Color(0.55, 0.85, 1.0, 1.0)
## Слой отрисовки искр: поверх персонажей и ловушки.
const ZAP_SPARK_Z_INDEX: int = 2

## Слой плоского наземного объекта: под персонажами (z = 0), но над землёй (z = -100).
const FLAT_GROUND_Z_INDEX: int = -5
## Масштаб спрайта самой катушки: компактная ловушка под ногами героя.
## Широкий голубой круг радиуса действия (attack_range = 75.0) не меняется.
const COIL_SPRITE_SCALE: Vector2 = Vector2(0.65, 0.65)
## Радиус действия ловушки (замедление + цепная молния), px.
## Радиус дочернего CollisionShape2D синхронизируется с этим значением в _ready().
@export var attack_range: float = 75.0

## Множитель урона цепной молнии от уровней улучшения здания (по умолчанию 1.0).
var damage_multiplier: float = 1.0

var _chain_timer: Timer = null
var _slow_timer: Timer = null
var _lightning_tween: Tween = null
var _flash_tween: Tween = null
## Постоянная голубая подсветка ловушки (создаётся программно в _ready).
var _trap_light: PointLight2D = null
var _trap_light_tween: Tween = null

@onready var _lightning: Line2D = get_node_or_null("Lightning") as Line2D


func _ready() -> void:
	# Ловушка ничего не блокирует и ловит только слой 4 (Enemies).
	collision_layer = 0
	collision_mask = ENEMIES_LAYER_BIT
	# Плоский наземный объект: персонажи ходят поверх ловушки.
	z_index = FLAT_GROUND_Z_INDEX
	_apply_coil_scale()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_sync_collision_radius()
	_chain_timer = _setup_timer("ChainTimer", CHAIN_INTERVAL, _on_chain_tick)
	_slow_timer = _setup_timer("SlowTimer", SLOW_REFRESH_TIME, _on_slow_tick)
	if not DayNightManager.night_started.is_connected(_on_phase_changed):
		DayNightManager.night_started.connect(_on_phase_changed)
	if not DayNightManager.day_started.is_connected(_on_phase_changed):
		DayNightManager.day_started.connect(_on_phase_changed)
	_apply_chain_interval()
	_build_range_visuals()
	_build_trap_light()


## Ночь/день сменились — пересчитываем интервал цепной молнии (модификатор дождя).
func _on_phase_changed(_wave: int) -> void:
	_apply_chain_interval()


## Интервал цепной молнии с учётом «Кислотного дождя» (в 1.5 раза чаще).
func _apply_chain_interval() -> void:
	if _chain_timer == null:
		return
	var rate_mult: float = ACID_RAIN_RATE_MULTIPLIER if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_ACID_RAIN) else 1.0
	var wait: float = CHAIN_INTERVAL / rate_mult
	if is_equal_approx(_chain_timer.wait_time, wait):
		return
	_chain_timer.wait_time = wait
	if not _chain_timer.is_stopped():
		_chain_timer.start()


## Уменьшает спрайт самой катушки (COIL_SPRITE_SCALE = 0.65), не меняя
## широкий голубой круг радиуса действия (attack_range = 75.0).
func _apply_coil_scale() -> void:
	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		sprite.scale = COIL_SPRITE_SCALE


## Приводит радиус CollisionShape2D к attack_range: копия формы создаётся,
## чтобы не менять общий ресурс CircleShape2D из сцены ElectricTrap.tscn.
func _sync_collision_radius() -> void:
	var shape_node: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return
	if shape_node.shape is CircleShape2D:
		var circle: CircleShape2D = (shape_node.shape as CircleShape2D).duplicate() as CircleShape2D
		circle.radius = attack_range
		shape_node.shape = circle
	else:
		var new_circle: CircleShape2D = CircleShape2D.new()
		new_circle.radius = attack_range
		shape_node.shape = new_circle


## Программно рисует постоянную зону действия ловушки: полупрозрачный голубой
## круг (Polygon2D) и яркий замкнутый контур (Line2D) по окружности attack_range.
## Узлы создаются один раз в _ready и живут до удаления ловушки.
func _build_range_visuals() -> void:
	# Убираем старые узлы, если они уже были добавлены (например, перезапуск _ready).
	var old_fill: Node = get_node_or_null("RangeFill")
	if old_fill != null:
		old_fill.queue_free()
	var old_ring: Node = get_node_or_null("RangeRing")
	if old_ring != null:
		old_ring.queue_free()
	var ring_points: PackedVector2Array = PackedVector2Array()
	for i in ZONE_RING_SEGMENTS:
		var angle: float = TAU * float(i) / float(ZONE_RING_SEGMENTS)
		ring_points.append(Vector2.RIGHT.rotated(angle) * attack_range)
	# Полупрозрачная заливка круга.
	var fill: Polygon2D = Polygon2D.new()
	fill.name = "RangeFill"
	fill.polygon = ring_points
	fill.color = ZONE_FILL_COLOR
	fill.z_index = -1
	add_child(fill)
	# Яркий контур кольца радиуса действия.
	var ring: Line2D = Line2D.new()
	ring.name = "RangeRing"
	ring.points = ring_points
	ring.closed = true
	ring.width = ZONE_RING_WIDTH
	ring.default_color = ZONE_RING_COLOR
	ring.joint_mode = Line2D.LINE_JOINT_ROUND
	ring.antialiased = true
	ring.z_index = -1
	add_child(ring)


# --- Замедление -------------------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	_apply_slow(body)


func _on_body_exited(body: Node2D) -> void:
	# Снимаем замедление при выходе (если зомби в другой ловушке — она подтвердит своё).
	if body != null and is_instance_valid(body) and body.has_method("set_slow"):
		body.set_slow(0.0)


func _on_slow_tick() -> void:
	for body in get_overlapping_bodies():
		_apply_slow(body)


func _apply_slow(body: Node2D) -> void:
	if body.has_method("set_slow"):
		body.set_slow(SLOW_FACTOR)


# --- Цепная молния ----------------------------------------------------------

func _on_chain_tick() -> void:
	var targets: Array[Node2D] = _gather_chain_targets()
	if targets.is_empty():
		return
	var chain_damage: int = maxi(roundi(float(CHAIN_DAMAGE) * damage_multiplier), 1)
	for target in targets:
		if target.has_method("take_damage"):
			target.take_damage(chain_damage)
	SoundManager.play("zap", ZAP_SOUND_DB)
	_show_lightning(targets)


## Собирает до CHAIN_TARGETS живых врагов внутри зоны.
func _gather_chain_targets() -> Array[Node2D]:
	var targets: Array[Node2D] = []
	for body in get_overlapping_bodies():
		if targets.size() >= CHAIN_TARGETS:
			break
		if body is Node2D and body.is_in_group(ENEMIES_GROUP):
			targets.append(body as Node2D)
	return targets


## Рисует разряды линиями от ловушки к целям и плавно гасит их.
## На каждую поражённую цель дополнительно спавнит временный голубой Line2D
## от центра ловушки к врагу (исчезает через BOLT_FADE_TIME = 0.15 сек).
func _show_lightning(targets: Array[Node2D]) -> void:
	_flash()
	_play_zap_light()
	_spawn_zap_sparks(targets)
	_spawn_bolt_lines(targets)
	if _lightning == null or not is_inside_tree():
		return
	var points: PackedVector2Array = PackedVector2Array()
	points.append(Vector2.ZERO)
	for target in targets:
		points.append(to_local(target.global_position))
	_lightning.points = points
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	_lightning.modulate.a = 1.0
	_lightning_tween = create_tween()
	_lightning_tween.tween_property(_lightning, "modulate:a", 0.0, LIGHTNING_FADE_TIME)


## Спавнит по временному Line2D на каждую цель: от центра ловушки к врагу.
func _spawn_bolt_lines(targets: Array[Node2D]) -> void:
	if not is_inside_tree():
		return
	for target in targets:
		if target == null or not is_instance_valid(target):
			continue
		var line: Line2D = Line2D.new()
		line.name = "Bolt"
		line.width = BOLT_WIDTH
		line.default_color = BOLT_COLOR
		line.z_index = 1
		line.points = PackedVector2Array([Vector2.ZERO, to_local(target.global_position)])
		add_child(line)
		var tween: Tween = line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, BOLT_FADE_TIME)
		tween.tween_callback(line.queue_free)


## Короткая вспышка самой ловушки (фидбек, если нет узла "Lightning").
func _flash() -> void:
	if not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	modulate = Color(1.6, 1.9, 2.4)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, LIGHTNING_FADE_TIME)


## Возвращает Timer с именем node_name (берёт существующий или создаёт).
func _setup_timer(node_name: String, wait: float, handler: Callable) -> Timer:
	var timer: Timer = get_node_or_null(node_name) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = node_name
		add_child(timer)
	timer.wait_time = wait
	timer.one_shot = false
	timer.autostart = true
	if not timer.timeout.is_connected(handler):
		timer.timeout.connect(handler)
	return timer


# --- Визуал: постоянная подсветка, вспышка разряда, искры --------------------

## Создаёт постоянный голубой PointLight2D (радиус ~45 px, аддитивный режим).
func _build_trap_light() -> void:
	if _trap_light != null and is_instance_valid(_trap_light):
		return
	if has_node("TrapLight"):
		_trap_light = get_node("TrapLight") as PointLight2D
		if _trap_light != null:
			return
	_trap_light = PointLight2D.new()
	_trap_light.name = "TrapLight"
	_trap_light.texture = _make_radial_light_texture(TRAP_LIGHT_TEXTURE_SIZE, TRAP_LIGHT_GRADIENT_STOPS)
	_trap_light.color = TRAP_LIGHT_COLOR
	_trap_light.energy = TRAP_LIGHT_ENERGY
	_trap_light.texture_scale = TRAP_LIGHT_TEXTURE_SCALE
	_trap_light.blend_mode = Light2D.BLEND_MODE_ADD
	_trap_light.position = TRAP_LIGHT_OFFSET
	add_child(_trap_light)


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


## Яркая вспышка голубого света в момент разряда: энергия подскакивает до
## ZAP_FLASH_ENERGY и плавно гаснет обратно до TRAP_LIGHT_ENERGY.
func _play_zap_light() -> void:
	if _trap_light == null or not is_instance_valid(_trap_light) or not is_inside_tree():
		return
	if _trap_light_tween != null and _trap_light_tween.is_valid():
		_trap_light_tween.kill()
	_trap_light.energy = ZAP_FLASH_ENERGY
	_trap_light_tween = create_tween()
	_trap_light_tween.tween_property(_trap_light, "energy", TRAP_LIGHT_ENERGY, LIGHTNING_FADE_TIME)


## Спавнит короткоживущие мелкие голубые искры в точке каждого поражённого
## зомби (одноразовые CPUParticles2D, удаляются после затухания).
func _spawn_zap_sparks(targets: Array[Node2D]) -> void:
	if not is_inside_tree():
		return
	var spark_texture: Texture2D = load(SPARK_TEXTURE_PATH) as Texture2D
	for target in targets:
		if target == null or not is_instance_valid(target):
			continue
		var sparks: CPUParticles2D = CPUParticles2D.new()
		sparks.name = "ZapSparks"
		sparks.texture = spark_texture
		sparks.amount = ZAP_SPARK_AMOUNT
		sparks.lifetime = ZAP_SPARK_LIFETIME
		sparks.one_shot = true
		sparks.explosiveness = 0.95
		sparks.direction = Vector2.UP
		sparks.spread = 180.0
		sparks.gravity = ZAP_SPARK_GRAVITY
		sparks.initial_velocity_min = ZAP_SPARK_SPEED_MIN
		sparks.initial_velocity_max = ZAP_SPARK_SPEED_MAX
		sparks.scale_amount_min = ZAP_SPARK_SCALE_MIN
		sparks.scale_amount_max = ZAP_SPARK_SCALE_MAX
		sparks.color = ZAP_SPARK_COLOR
		sparks.z_index = ZAP_SPARK_Z_INDEX
		add_child(sparks)
		sparks.global_position = target.global_position
		sparks.emitting = true
		var tween: Tween = sparks.create_tween()
		tween.tween_interval(ZAP_SPARK_LIFETIME + 0.1)
		tween.tween_callback(sparks.queue_free)
