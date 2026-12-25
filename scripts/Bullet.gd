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
const ENEMIES_GROUP: String = "enemies"
const PLAYER_GROUP: String = "player"
## «Рикошет»: шанс отскока в соседнего зомби и радиус поиска этого зомби, px.
const RICOCHET_CHANCE: float = 0.5
const RICOCHET_RANGE: float = 180.0
## Жёлтая всплывающая цифра критического урона (карточка «Критический выстрел»).
const CRIT_TEXT_COLOR: Color = Color(1.0, 0.9, 0.25)
const CRIT_TEXT_OFFSET_Y: float = -34.0
## Минимальная длительность жизни снаряда, сек (защита от нулевого таймера).
const MIN_LIFETIME: float = 0.05

## Скорость полёта, px/сек.
@export var speed: float = 450.0
## Урон при попадании.
@export var damage: int = 15
## Направление полёта (нормализуется в _ready).
@export var direction: Vector2 = Vector2.RIGHT

## Зажигательный снаряд (карточка «Зажигательные патроны»): поджигает цель.
var ignite: bool = false
## Множитель дальности полёта (карточка «Снайперская кучность»): 1.35 = +35%.
var lifetime_mult: float = 1.0
## Сколько ещё зомби пуля пробьёт насквозь (карточка «Бронебойные пули»).
var pierce_left: int = 0
## «Рикошет»: при попадании пуля может отскочить в соседнего зомби (один раз).
var ricochet: bool = false
## «Критический выстрел»: шанс и множитель урона (0 — критов нет).
var crit_chance: float = 0.0
var crit_multiplier: float = 2.5
## «Вампиризм»: сколько HP восстановить герою за убийство этим выстрелом.
var lifesteal: int = 0

var _is_spent: bool = false
var _life_timer: Timer = null
## ID уже задетых тел: пробитие и рикошет не бьют одного зомби дважды.
var _hit_ids: Array[int] = []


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
	var body_id: int = body.get_instance_id()
	if _hit_ids.has(body_id):
		return
	_hit_ids.append(body_id)
	# «Критический выстрел»: шанс нанести ×2.5 урона и жёлтая цифра урона.
	var final_damage: int = damage
	var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
	if is_crit:
		final_damage = maxi(int(round(float(damage) * crit_multiplier)), 1)
	body.take_damage(final_damage)
	if is_crit:
		FloatingText.spawn(get_parent(), body.global_position + Vector2(0.0, CRIT_TEXT_OFFSET_Y), "КРИТ! -%d" % final_damage, CRIT_TEXT_COLOR)
	if ignite and body.has_method("ignite"):
		body.ignite()
	_try_lifesteal(body)
	# «Рикошет»: с шансом 50% пуля отскакивает в соседнего зомби и летит дальше.
	if _try_ricochet(body):
		return
	# «Бронебойные пули»: пробиваем следующего зомби насквозь.
	if pierce_left > 0:
		pierce_left -= 1
		return
	_despawn()


## «Вампиризм»: если этот выстрел убил зомби — лечим героя на lifesteal HP.
func _try_lifesteal(body: Node2D) -> void:
	if lifesteal <= 0:
		return
	if not body.has_method("is_dead") or not body.is_dead():
		return
	var player: Node = get_tree().get_first_node_in_group(PLAYER_GROUP)
	if player != null and player.has_method("heal"):
		player.heal(lifesteal)


## «Рикошет»: с шансом RICOCHET_CHANCE разворачивает пулю в ближайшего другого
## живого зомби в радиусе RICOCHET_RANGE. Возвращает true, если отскок удался.
func _try_ricochet(exclude: Node2D) -> bool:
	if not ricochet or randf() >= RICOCHET_CHANCE:
		return false
	var target: Node2D = _find_ricochet_target(exclude)
	if target == null:
		return false
	var to_target: Vector2 = target.global_position - global_position
	if to_target.length_squared() <= 0.0001:
		return false
	direction = to_target.normalized()
	rotation = direction.angle()
	# Один отскок на пулю, чтобы не было бесконечной цепочки.
	ricochet = false
	return true


## Ближайший живой зомби (кроме exclude и уже задетых) в радиусе RICOCHET_RANGE.
func _find_ricochet_target(exclude: Node2D) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	var range_sq: float = RICOCHET_RANGE * RICOCHET_RANGE
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy == exclude:
			continue
		if _hit_ids.has(enemy.get_instance_id()):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var d: float = global_position.distance_squared_to(enemy.global_position)
		if d <= range_sq and d < best_dist:
			best_dist = d
			best = enemy
	return best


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
	# Дальность полёта с учётом карточки «Снайперская кучность» (+35% времени).
	timer.wait_time = maxf(LIFETIME * lifetime_mult, MIN_LIFETIME)
	timer.one_shot = true
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_life_timeout):
		timer.timeout.connect(_on_life_timeout)
	return timer
