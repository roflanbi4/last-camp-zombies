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

## Параметры визуального отклика на урон: короткая ярко-белая вспышка
## (как у зомби, 0.08 с через Tween) + лёгкая тряска визуала.
const HIT_FLASH_COLOR: Color = Color(2.2, 2.2, 2.2)
const HIT_FLASH_TIME: float = 0.08
const SHAKE_OFFSET: float = 2.5
const SHAKE_STEP_TIME: float = 0.05

## Компактная полоска HP над баррикадой (создаётся программно в _ready).
const HP_BAR_WIDTH: float = 32.0
const HP_BAR_HEIGHT: float = 4.0
const HP_BAR_OFFSET_Y: float = -16.0
const HP_BAR_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const HP_BAR_FULL_COLOR: Color = Color(0.25, 0.9, 0.3, 1.0)
const HP_BAR_EMPTY_COLOR: Color = Color(0.9, 0.15, 0.15, 1.0)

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
var _hp_bar: Node2D = null
var _hp_bar_fill: ColorRect = null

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
	_build_hp_bar()
	if not hp_changed.is_connected(_on_hp_changed):
		hp_changed.connect(_on_hp_changed)
	# Первый hp_changed шлём отложенно: слушатели успевают подключиться в своём _ready.
	_announce_hp.call_deferred()


## Применяет урон. Значения <= 0 и повторный урон после разрушения игнорируются.
func take_damage(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	current_hp = maxi(current_hp - amount, 0)
	# Полоска HP появляется только при получении урона и обновляется здесь же.
	if _hp_bar != null:
		_hp_bar.visible = true
	_refresh_hp_bar()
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
	_refresh_hp_bar()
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
	destroyed.emit()
	# Снимаем коллизию и удаляем стену (проход для зомби открывается).
	collision_layer = 0
	queue_free()


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)


# --- Полоска HP -------------------------------------------------------------

## Создаёт компактную полоску HP над баррикадой: ColorRect-фон + цветная заливка.
## Изначально скрыта и показывается только при получении урона.
func _build_hp_bar() -> void:
	if _hp_bar != null:
		return
	_hp_bar = Node2D.new()
	_hp_bar.name = "HpBar"
	_hp_bar.position = Vector2(0.0, HP_BAR_OFFSET_Y)
	_hp_bar.z_index = 5
	_hp_bar.visible = false
	var origin: Vector2 = Vector2(-HP_BAR_WIDTH * 0.5, -HP_BAR_HEIGHT * 0.5)
	var bg: ColorRect = ColorRect.new()
	bg.name = "Background"
	bg.color = HP_BAR_BG_COLOR
	bg.position = origin
	bg.size = Vector2(HP_BAR_WIDTH, HP_BAR_HEIGHT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_child(bg)
	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.name = "Fill"
	_hp_bar_fill.color = HP_BAR_FULL_COLOR
	_hp_bar_fill.position = origin
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH, HP_BAR_HEIGHT)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_child(_hp_bar_fill)
	add_child(_hp_bar)
	_refresh_hp_bar()


## Пересчитывает ширину и цвет заливки по текущему HP (зелёный -> красный).
func _refresh_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = get_hp_ratio()
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH * ratio, HP_BAR_HEIGHT)
	_hp_bar_fill.color = HP_BAR_EMPTY_COLOR.lerp(HP_BAR_FULL_COLOR, ratio)


## Реакция на изменение HP (лечение, апгрейд) без принудительного показа полоски.
func _on_hp_changed(_current_hp: int, _max_hp: int) -> void:
	_refresh_hp_bar()
