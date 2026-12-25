class_name GearPickup
extends Node2D
## Физическая шестерёнка на земле: выпадает из убитого зомби, подпрыгивает при
## спавне и притягивается магнитом к Player, когда тот подходит ближе
## MAGNET_RADIUS (110 px). При подборе начисляет шестерёнки в GameManager со
## звуком SoundManager.play("gear"). В начале дня (DAY) все оставшиеся на земле
## шестерёнки автоматически слетаются к игроку.
##
## Создаётся через GearPickup.spawn(parent, world_pos, amount).

const PLAYER_GROUP: String = "player"
const GEAR_TEXTURE_PATH: String = "res://assets/sprites/gear_icon.png"
## Радиус действия магнита, px.
const MAGNET_RADIUS: float = 110.0
## «Магнит мусорщика» (карточка scavenger_magnet): множитель радиуса магнита.
const SCAVENGER_MAGNET_MULTIPLIER: float = 2.0
## Дистанция, на которой шестерёнка считается подобранной, px.
const COLLECT_RADIUS: float = 14.0
## Скорость полёта к игроку: стартовая, максимальная и ускорение, px/с и px/с².
const MAGNET_MIN_SPEED: float = 140.0
const MAGNET_MAX_SPEED: float = 520.0
const MAGNET_ACCEL: float = 900.0
## Скорость автосбора в начале дня (DAY), px/с.
const DAY_FLY_SPEED: float = 900.0
## Подпрыгивание при спавне: высота (px) и длительности фаз (сек).
const SPAWN_HOP_HEIGHT: float = 12.0
const SPAWN_HOP_TIME: float = 0.16
const SPAWN_LAND_TIME: float = 0.12
## Масштаб спрайта и слой отрисовки (поверх земли, под UI/всплывающим текстом).
const SPRITE_SCALE: float = 0.8
const Z_INDEX: int = 2
## Всплывающий текст «+N ⚙» и громкость звука подбора.
const GEAR_TEXT_COLOR: Color = Color(1.0, 0.85, 0.35)
const GEAR_TEXT_OFFSET_Y: float = -22.0
const GEAR_SOUND_DB: float = -6.0

## Сколько шестерёнок даст эта штука при подборе.
var amount: int = 1

var _sprite: Sprite2D = null
var _player: Node2D = null
## Текущая скорость притяжения магнитом, px/с.
var _magnet_speed: float = 0.0
## Режим автосбора в начале дня: летим к игроку с любой дистанции.
var _day_collect: bool = false
var _collected: bool = false


## Спавнит шестерёнку в parent в мировой точке world_pos.
## Если родитель недоступен — начисляет шестерёнки сразу (подстраховка).
static func spawn(parent: Node, world_pos: Vector2, gear_amount: int) -> void:
	if gear_amount <= 0:
		return
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		GameManager.add_resource(GameManager.RES_GEARS, gear_amount)
		return
	var pickup: GearPickup = GearPickup.new()
	pickup.name = "GearPickup"
	pickup.amount = gear_amount
	parent.add_child(pickup)
	pickup.global_position = world_pos


func _ready() -> void:
	z_index = Z_INDEX
	_build_sprite()
	_play_spawn_hop()
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)
	# Если шестерёнка появилась уже днём — сразу летит к игроку.
	if DayNightManager.get_phase_name() == DayNightManager.PHASE_DAY_NAME:
		_day_collect = true


## Создаёт спрайт шестерёнки из assets/sprites/gear_icon.png.
func _build_sprite() -> void:
	if _sprite != null:
		return
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	var texture: Texture2D = load(GEAR_TEXTURE_PATH) as Texture2D
	if texture != null:
		_sprite.texture = texture
	_sprite.scale = Vector2.ONE * SPRITE_SCALE
	add_child(_sprite)


## Лёгкое подпрыгивание при спавне: спрайт выпрыгивает вверх, увеличивается
## из меньшего масштаба и приземляется обратно (Tween, без шейдеров).
func _play_spawn_hop() -> void:
	if _sprite == null or not is_inside_tree():
		return
	var base_pos: Vector2 = _sprite.position
	_sprite.scale = Vector2.ONE * SPRITE_SCALE * 0.6
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sprite, "position:y", base_pos.y - SPAWN_HOP_HEIGHT, SPAWN_HOP_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_sprite, "scale", Vector2.ONE * SPRITE_SCALE, SPAWN_HOP_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_property(_sprite, "position:y", base_pos.y, SPAWN_LAND_TIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Магнит: в радиусе MAGNET_RADIUS шестерёнка ускоряется к живому игроку.
## В режиме дня (_day_collect) летит к игроку с любой дистанции.
func _process(delta: float) -> void:
	if _collected:
		return
	var player: Node2D = _get_player()
	if player == null:
		return
	if _day_collect:
		_fly_to_player(player, DAY_FLY_SPEED, delta)
		return
	var player_alive: bool = true
	if player is Player:
		player_alive = not (player as Player).is_dead
	if not player_alive:
		return
	var dist: float = global_position.distance_to(player.global_position)
	if dist <= _get_magnet_radius():
		_magnet_speed = minf(_magnet_speed + MAGNET_ACCEL * delta, MAGNET_MAX_SPEED)
		var step: float = maxf(_magnet_speed, MAGNET_MIN_SPEED) * delta
		global_position = global_position.move_toward(player.global_position, step)
	else:
		_magnet_speed = 0.0
	if global_position.distance_to(player.global_position) <= COLLECT_RADIUS:
		_collect()


## Итоговый радиус магнита: ×2 при карточке «Магнит мусорщика».
func _get_magnet_radius() -> float:
	if bool(GameManager.get_modifier("scavenger_magnet", false)):
		return MAGNET_RADIUS * SCAVENGER_MAGNET_MULTIPLIER
	return MAGNET_RADIUS


## Полёт к игроку в начале дня и подбор по достижении.
func _fly_to_player(player: Node2D, speed: float, delta: float) -> void:
	global_position = global_position.move_toward(player.global_position, speed * delta)
	if global_position.distance_to(player.global_position) <= COLLECT_RADIUS:
		_collect()


## Начисляет шестерёнки, показывает «+N ⚙», играет звук и удаляет узел.
func _collect() -> void:
	if _collected:
		return
	_collected = true
	GameManager.add_resource(GameManager.RES_GEARS, amount)
	var parent: Node = get_parent()
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		FloatingText.spawn(parent, global_position + Vector2(0.0, GEAR_TEXT_OFFSET_Y), "+%d ⚙" % amount, GEAR_TEXT_COLOR)
	SoundManager.play("gear", GEAR_SOUND_DB)
	queue_free()


## Начался день — все оставшиеся шестерёнки слетаются к игроку.
func _on_day_started(_wave: int) -> void:
	_day_collect = true


## Живой игрок из группы "player" (кэшируется) или null.
func _get_player() -> Node2D:
	if _player != null and is_instance_valid(_player):
		return _player
	var node: Node = get_tree().get_first_node_in_group(PLAYER_GROUP)
	if node is Node2D:
		_player = node as Node2D
	else:
		_player = null
	return _player
