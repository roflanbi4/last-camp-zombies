class_name ResourceNode
extends StaticBody2D
## Добываемый узел ресурса (дерево / кучка металлолома).
##
## Физический слой: 3 (Resources) — задаётся в коде из соображений строгости.
## Группа: "<resource_type>_node" (wood_node / scrap_node) добавляется в _ready.
## Визуал ожидается в дочернем узле "Visual" (Node2D); если его нет — анимация пропускается.

## Слой 3 = Resources => битовое значение 4 в физических масках.
const RESOURCES_LAYER_BIT: int = 4
const GROUP_SUFFIX: String = "_node"
## Параметры эффекта сжатия/растяжения (squash & stretch) через Tween.
const SPLAT_SCALE_X: float = 0.82
const SPLAT_SCALE_Y: float = 1.14
const SPLAT_HIT_TIME: float = 0.07
## Текстура визуала для металлолома: сцена по умолчанию содержит дерево (tree.png).
const SCRAP_TEXTURE_PATH: String = "res://assets/sprites/scrap_pile.png"
const SPRITE_NODE_PATH: String = "Visual/Sprite2D"
## Всплывающий текст добычи: цвета по типу ресурса, подъём над узлом, громкость звука.
const FLOAT_WOOD_COLOR: Color = Color(0.85, 0.62, 0.36)
const FLOAT_SCRAP_COLOR: Color = Color(0.78, 0.84, 0.9)
const FLOAT_OFFSET_Y: float = -20.0
const MINE_SOUND_DB: float = -8.0
## Тень под основанием ресурса (оврал, полупрозрачный, за визуалом).
const SHADOW_COLOR: Color = Color(0, 0, 0, 0.35)
const SHADOW_Z_INDEX: int = -1
const SHADOW_OVAL_WIDTH: float = 24.0
const SHADOW_OVAL_HEIGHT: float = 10.0

@export_enum("wood", "scrap") var resource_type: String = "wood"
## Максимальный запас ресурса в узле.
@export var max_amount: int = 30
## Время восстановления после полной добычи, сек.
@export var respawn_time: float = 45.0

var _current_amount: int = 0
var _is_depleted: bool = false
var _hit_tween: Tween = null
var _respawn_timer: Timer = null
var _default_collision_layer: int = RESOURCES_LAYER_BIT
## Тень под основанием (Polygon2D овал).
var _shadow: Polygon2D = null


@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D
@onready var _sprite: Sprite2D = get_node_or_null(SPRITE_NODE_PATH) as Sprite2D


func _ready() -> void:
	# Строго фиксируем слой 3 (Resources).
	collision_layer = RESOURCES_LAYER_BIT
	_current_amount = max_amount
	add_to_group(resource_type + GROUP_SUFFIX)
	_respawn_timer = _setup_timer("RespawnTimer", _on_respawn_timeout)
	_apply_resource_texture()
	_build_shadow()
	_set_active(true)


## Визуал зависит от типа ресурса: wood -> tree.png (из сцены), scrap -> scrap_pile.png.
func _apply_resource_texture() -> void:
	if _sprite == null or resource_type != "scrap":
		return
	var texture: Texture2D = load(SCRAP_TEXTURE_PATH) as Texture2D
	if texture != null:
		_sprite.texture = texture


## Публичный API добычи. Возвращает фактически добытое количество (0..power).
func mine(power: int) -> int:
	if _is_depleted or power <= 0:
		return 0
	var extracted: int = mini(power, _current_amount)
	_current_amount -= extracted
	_play_hit_animation()
	_play_mine_feedback(extracted)
	if _current_amount <= 0:
		_deplete()
	return extracted


## Фидбек добычи: всплывающий «+N» над узлом и ретро-звук удара
## (топор по дереву для wood, звон по металлу для scrap).
func _play_mine_feedback(extracted: int) -> void:
	if extracted <= 0:
		return
	var is_scrap: bool = resource_type == "scrap"
	var color: Color = FLOAT_SCRAP_COLOR if is_scrap else FLOAT_WOOD_COLOR
	FloatingText.spawn(get_parent(), global_position + Vector2(0.0, FLOAT_OFFSET_Y), "+%d" % extracted, color)
	SoundManager.play("clank" if is_scrap else "chop", MINE_SOUND_DB)


func get_resource_type() -> String:
	return resource_type


func get_amount() -> int:
	return _current_amount


func is_depleted() -> bool:
	return _is_depleted


func is_mineable() -> bool:
	return not _is_depleted and _current_amount > 0


## Эффект сжатия/растяжения визуала при ударе (Tween, без шейдеров).
func _play_hit_animation() -> void:
	if _visual == null or not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	var base_scale: Vector2 = Vector2.ONE
	var squashed: Vector2 = Vector2(base_scale.x * SPLAT_SCALE_X, base_scale.y * SPLAT_SCALE_Y)
	_hit_tween = create_tween()
	_hit_tween.tween_property(_visual, "scale", squashed, SPLAT_HIT_TIME)
	_hit_tween.tween_property(_visual, "scale", base_scale, SPLAT_HIT_TIME * 2.0)


func _deplete() -> void:
	_is_depleted = true
	_set_active(false)
	if _respawn_timer != null:
		_respawn_timer.start(respawn_time)


func _set_active(active: bool) -> void:
	visible = active
	collision_layer = _default_collision_layer if active else 0


func _on_respawn_timeout() -> void:
	_is_depleted = false
	_current_amount = max_amount
	_set_active(true)


## Создаёт компактную тень под основанием ресурса (оврал, z_index = -1).
func _build_shadow() -> void:
	if _shadow != null:
		return
	_shadow = Polygon2D.new()
	_shadow.name = "Shadow"
	_shadow.z_index = SHADOW_Z_INDEX
	_shadow.color = SHADOW_COLOR
	_shadow.polygon = _make_shadow_oval(SHADOW_OVAL_WIDTH, SHADOW_OVAL_HEIGHT)
	add_child(_shadow)


## Точки овала шириной width и высотой height для тени.
func _make_shadow_oval(width: float, height: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var segments: int = 12
	for i in segments:
		var angle: float = TAU * float(i) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * Vector2(width * 0.5, height * 0.5))
	return points


## Возвращает Timer с именем node_name: берёт существующий узел или создаёт в коде.
func _setup_timer(node_name: String, handler: Callable) -> Timer:
	var timer: Timer = get_node_or_null(node_name) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = node_name
		timer.one_shot = true
		add_child(timer)
	timer.one_shot = true
	if not timer.timeout.is_connected(handler):
		timer.timeout.connect(handler)
	return timer
