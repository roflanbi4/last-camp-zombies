class_name Bullet
extends Area2D
## Снаряд турелей и игрока. Летит по заданному направлению и наносит урон
## первому врагу на пути.
##
## Физический слой: 5 (Projectiles) => бит 16 — задаётся в коде.
## Маска: слой 4 (Enemies) => бит 8 — ловим только зомби.
## Автоудаление через LIFETIME секунд или при попадании во врага.
## Урон передаётся через take_damage(damage) (см. Zombie.gd).

## Слой 5 = Projectiles => битовое значение 16.
const PROJECTILES_LAYER_BIT: int = 16
## Маска: слой 4 = Enemies => битовое значение 8.
const ENEMIES_LAYER_BIT: int = 8
## Время жизни снаряда до автоудаления, сек.
const LIFETIME: float = 2.0

## Скорость полёта, px/сек.
@export var speed: float = 450.0
## Урон при попадании.
@export var damage: int = 15
## Направление полёта (нормализуется в _ready).
@export var direction: Vector2 = Vector2.RIGHT

## Зажигательный снаряд (карточка «Зажигательные патроны»): поджигает цель.
var ignite: bool = false
var _is_spent: bool = false
var _life_timer: Timer = null


func _ready() -> void:
	# Строго фиксируем слой снаряда (5) и маску врагов (4).
	collision_layer = PROJECTILES_LAYER_BIT
	collision_mask = ENEMIES_LAYER_BIT
	direction = _normalize_direction(direction)
	rotation = direction.angle()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_life_timer = _setup_life_timer()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta


## Направляет снаряд: задаёт вектор полёта и урон (вызывает Turret).
func launch(dir: Vector2, dmg: int) -> void:
	direction = _normalize_direction(dir)
	damage = dmg
	rotation = direction.angle()


## Включает/выключает поджог цели при попадании (карточка incendiary_ammo).
func set_ignite(value: bool) -> void:
	ignite = value


## Возвращает нормализованное направление; вырожденный вектор заменяем вправо.
func _normalize_direction(vec: Vector2) -> Vector2:
	if vec.length_squared() > 0.0001:
		return vec.normalized()
	return Vector2.RIGHT


func _on_body_entered(body: Node2D) -> void:
	if _is_spent:
		return
	if not body.has_method("take_damage"):
		return
	body.take_damage(damage)
	if ignite and body.has_method("ignite"):
		body.ignite()
	_despawn()


func _despawn() -> void:
	if _is_spent:
		return
	_is_spent = true
	if _life_timer != null:
		_life_timer.stop()
	queue_free()


func _on_life_timeout() -> void:
	_despawn()


## Возвращает Timer жизни с именем "LifeTimer" (берёт существующий или создаёт).
func _setup_life_timer() -> Timer:
	var timer: Timer = get_node_or_null("LifeTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "LifeTimer"
		add_child(timer)
	timer.wait_time = LIFETIME
	timer.one_shot = true
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_life_timeout):
		timer.timeout.connect(_on_life_timeout)
	return timer
