class_name GameOverUI
extends CanvasLayer
## Экран поражения (CanvasLayer, PROCESS_MODE_ALWAYS): строится в коде.
##
## Подписывается на Campfire.campfire_destroyed, ставит игру на паузу и показывает
## пережитые ночи и заработанные за забег шестерёнки.
## «Второй шанс (Реклама)» — один раз за забег: при успехе лечит костёр на 50%,
## уничтожает зомби в радиусе 350 px от костра и продолжает игру.
## «В главное меню» — сохраняет шестерёнки, показывает межстраничную рекламу
## и перезагружает сцену (MainMenuUI откроется автоматически при старте).
##
## Зависимости: GameManager, DayNightManager, YandexSDK, Campfire (группа "campfire"),
## зомби в группе "enemies" (Zombie.gd).

const CAMPFIRE_GROUP: String = "campfire"
const ENEMIES_GROUP: String = "enemies"
const REVIVE_HP_RATIO: float = 0.5
const NUKE_RADIUS: float = 350.0
const BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.75)
const TITLE_COLOR: Color = Color(1.0, 0.35, 0.3)
const GEARS_COLOR: Color = Color(1.0, 0.85, 0.35)
const BUTTON_MIN_SIZE: Vector2 = Vector2(360.0, 60.0)
const PANEL_WIDTH: float = 420.0
const EDGE_MARGIN: float = 24.0

var _survived_label: Label = null
var _gears_label: Label = null
var _revive_button: Button = null
var _revive_used: bool = false
var _shown: bool = false


func _ready() -> void:
	# Экран должен работать во время паузы.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	_build_ui()
	_bind_campfire.call_deferred()


## Поиск костра и подписка на его разрушение (один раз).
func _bind_campfire() -> void:
	var fire: Campfire = get_tree().get_first_node_in_group(CAMPFIRE_GROUP) as Campfire
	if fire == null:
		push_warning("GameOverUI: костёр не найден в группе '%s'." % CAMPFIRE_GROUP)
		return
	if not fire.campfire_destroyed.is_connected(_on_campfire_destroyed):
		fire.campfire_destroyed.connect(_on_campfire_destroyed)


# --- Построение интерфейса --------------------------------------------------

func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var bg: ColorRect = ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = EDGE_MARGIN
	center.offset_top = EDGE_MARGIN
	center.offset_right = -EDGE_MARGIN
	center.offset_bottom = -EDGE_MARGIN
	root.add_child(center)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)

	var title: Label = Label.new()
	title.text = "Костёр разрушен"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	column.add_child(title)

	_survived_label = _make_stat_label(Color.WHITE)
	column.add_child(_survived_label)
	_gears_label = _make_stat_label(GEARS_COLOR)
	column.add_child(_gears_label)

	_revive_button = _make_button("Второй шанс (Реклама)")
	_revive_button.pressed.connect(_on_revive_pressed)
	column.add_child(_revive_button)

	var menu_button: Button = _make_button("В главное меню")
	menu_button.pressed.connect(_on_menu_pressed)
	column.add_child(menu_button)


func _make_stat_label(color: Color) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_MIN_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	return button



# --- Показ и обработка поражения --------------------------------------------

func _on_campfire_destroyed() -> void:
	if _shown:
		return
	_shown = true
	_refresh_stats()
	visible = true
	get_tree().paused = true
	YandexSDK.gameplay_stop()


func _refresh_stats() -> void:
	# Пережитые ночи = текущая волна - 1 (волна считается с 1, начинается с дня).
	var survived: int = maxi(DayNightManager.current_wave - 1, 0)
	_survived_label.text = "Пережито ночей: %d" % survived
	_gears_label.text = "Шестерёнок за забег: %d" % GameManager.run_gears
	_revive_button.disabled = _revive_used
	_revive_button.text = "Второй шанс использован" if _revive_used else "Второй шанс (Реклама)"


func _on_revive_pressed() -> void:
	if _revive_used:
		return
	_revive_button.disabled = true
	YandexSDK.show_rewarded_ad(_revive_after_ad)


## Вызывается SDK после полного просмотра рекламы (пауза дерева снимается в YandexSDK._end_ad).
func _revive_after_ad() -> void:
	_revive_used = true
	var fire: Campfire = get_tree().get_first_node_in_group(CAMPFIRE_GROUP) as Campfire
	if fire != null:
		_clear_enemies_near(fire.global_position)
		fire.revive(REVIVE_HP_RATIO)
	_shown = false
	visible = false
	get_tree().paused = false
	YandexSDK.gameplay_start()


## Уничтожает всех зомби в радиусе NUKE_RADIUS от центра через take_damage (остаток HP).
func _clear_enemies_near(center: Vector2) -> void:
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		var enemy: Node2D = node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.global_position.distance_to(center) > NUKE_RADIUS:
			continue
		if enemy.has_method("take_damage") and enemy.has_method("get_hp"):
			enemy.take_damage(int(enemy.call("get_hp")))


func _on_menu_pressed() -> void:
	GameManager.save_progress()
	YandexSDK.ad_finished.connect(_reload_after_ad, CONNECT_ONE_SHOT)
	YandexSDK.show_fullscreen_ad()


func _reload_after_ad(_rewarded: bool) -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
