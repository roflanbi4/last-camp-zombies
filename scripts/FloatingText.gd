class_name FloatingText
extends RefCounted
## Лёгкий статический хелпер всплывающего текста (урон, добыча, шестерёнки).
##
## FloatingText.spawn(parent, global_pos, text, color) создаёт Node2D-контейнер
## с дочерним Label в parent, поднимает его вверх и плавно гасит через Tween
## (без шейдеров — безопасно для веб-сборки). Контейнер сам удаляется по окончании.
##
## parent — обычно родитель сущности (Main / контейнер спавна), чтобы текст
## пережил queue_free() зомби или ящика, на котором он появился.

## На сколько пикселей текст поднимается вверх за время жизни.
const RISE_DISTANCE: float = 26.0
## Полное время жизни текста, сек.
const LIFETIME: float = 0.7
## Размер и обводка шрифта, px (обводка — для читаемости на любом фоне).
const FONT_SIZE: int = 14
const OUTLINE_SIZE: int = 4
const OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
## Полуширина/высота области Label для центрирования вокруг точки спавна, px.
const LABEL_HALF_WIDTH: float = 48.0
const LABEL_HEIGHT: float = 32.0
## Рисуем поверх всех игровых объектов (спрайты, полоски HP z = 5).
const Z_INDEX: int = 20
## Группа всех активных всплывающих текстов (для отладки/тестов).
const GROUP: String = "floating_text"


## Спавнит всплывающий текст в parent в мировой точке global_pos.
static func spawn(parent: Node, global_pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	if text.is_empty():
		return
	var root: Node2D = Node2D.new()
	root.name = "FloatingText"
	root.z_index = Z_INDEX
	root.add_to_group(GROUP)
	var label: Label = Label.new()
	label.name = "Label"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.size = Vector2(LABEL_HALF_WIDTH * 2.0, LABEL_HEIGHT)
	label.position = Vector2(-LABEL_HALF_WIDTH, -LABEL_HEIGHT * 0.5)
	root.add_child(label)
	parent.add_child(root)
	root.global_position = global_pos
	var tween: Tween = root.create_tween()
	tween.tween_property(root, "position:y", root.position.y - RISE_DISTANCE, LIFETIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(root, "modulate:a", 0.0, LIFETIME) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(root.queue_free)
