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

## Параметры визуального отклика на урон.
const HIT_FLASH_COLOR: Color = Color(1.0, 0.45, 0.35)
const HIT_FLASH_TIME: float = 0.12
const SHAKE_OFFSET: float = 3.0
const SHAKE_STEP_TIME: float = 0.05
const DESTROY_FADE_COLOR: Color = Color(0.35, 0.30, 0.30, 0.8)
const DESTROY_FADE_TIME: float = 0.3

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

## Необязательный визуальный узел, который трясётся при ударе.
@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D


func _ready() -> void:
	# Строго фиксируем слой 1 (World).
	collision_layer = WORLD_LAYER_BIT
	add_to_group(CAMPFIRE_GROUP)
	if _visual != null:
		_base_visual_position = _visual.position
	# Мета-бонус HP из GameManager (campfire_hp_lvl) применяется к забегу.
	max_hp += int(GameManager.get_modifier("campfire_hp_bonus", 0))
	current_hp = max_hp
	# Первый hp_changed шлём отложенно: HUD главной сцены успевает подключиться
	# к сигналу в своём _ready (он выполняется после _ready этого узла).
	_announce_hp.call_deferred()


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


## Мигание и лёгкая тряска визуала при ударе (Tween, без шейдеров).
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
	# Мягкое затемнение как фидбек разрушения.
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", DESTROY_FADE_COLOR, DESTROY_FADE_TIME)


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)
