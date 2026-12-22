class_name Barricade
extends StaticBody2D
## Оборонительная стена по периметру лагеря.
##
## Физический слой: 1 (World) => бит 1 — задаётся в коде.
## Группа: "barricade" (добавляется в _ready):
##   * Мастерская (Workshop.gd) лечит повреждённые стены днём;
##   * зомби (Zombie.gd) бьют по стене, когда упираются в неё.
## Визуал: необязательный дочерний узел "Visual" (Node2D) — тряска при ударе.
## Отклик на урон — мигание modulate через Tween (без шейдеров, для веб-сборки).

## Слой 1 = World => битовое значение 1.
const WORLD_LAYER_BIT: int = 1
const BARRICADE_GROUP: String = "barricade"

## Параметры визуального отклика на урон.
const HIT_FLASH_COLOR: Color = Color(1.0, 0.5, 0.4)
const HIT_FLASH_TIME: float = 0.12
const SHAKE_OFFSET: float = 2.5
const SHAKE_STEP_TIME: float = 0.05

## Максимальный запас прочности стены (по балансу — 100 HP).
@export var max_hp: int = 100

## Текущий запас прочности (инициализируется в _ready из max_hp).
var current_hp: int = 0

## Сигнал об изменении HP (для HUD/полосы здоровья).
signal hp_changed(current_hp: int, max_hp: int)
## Сигнал о разрушении стены.
signal destroyed

var _is_destroyed: bool = false
var _hit_tween: Tween = null
var _base_visual_position: Vector2 = Vector2.ZERO

## Необязательный визуальный узел, который трясётся при ударе.
@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D


func _ready() -> void:
	# Строго фиксируем слой 1 (World).
	collision_layer = WORLD_LAYER_BIT
	add_to_group(BARRICADE_GROUP)
	if _visual != null:
		_base_visual_position = _visual.position
	# Множитель прочности из апгрейдов (GameManager: barricade_hp_mult).
	max_hp = roundi(float(max_hp) * float(GameManager.get_modifier("barricade_hp_mult", 1.0)))
	current_hp = max_hp
	# Первый hp_changed шлём отложенно: слушатели успевают подключиться в своём _ready.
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


## Восстанавливает прочность (Мастерская днём). Не выше max_hp.
func heal(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	if current_hp >= max_hp:
		return
	current_hp = mini(current_hp + amount, max_hp)
	hp_changed.emit(current_hp, max_hp)


## true, если стена повреждена (лечить имеет смысл) и ещё не разрушена.
func is_damaged() -> bool:
	return not _is_destroyed and current_hp < max_hp


func get_hp() -> int:
	return current_hp


func get_max_hp() -> int:
	return max_hp


## Доля здоровья от максимума (0.0..1.0) для прогресс-бара.
func get_hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(current_hp) / float(max_hp)


func is_destroyed() -> bool:
	return _is_destroyed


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
	destroyed.emit()
	# Снимаем коллизию и удаляем стену (проход для зомби открывается).
	collision_layer = 0
	queue_free()


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)
