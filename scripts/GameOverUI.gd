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
const BG_COLOR: Color = Color(0.03, 0.04, 0.06, 0.82)
const TITLE_COLOR: Color = Color(1.0, 0.45, 0.35)
const GEARS_COLOR: Color = Color(1.0, 0.85, 0.35)
const BUTTON_MIN_SIZE: Vector2 = Vector2(360.0, 60.0)
const PANEL_WIDTH: float = 420.0
const EDGE_MARGIN: float = 24.0
## Тёмно-графитовая палитра с оранжевым акцентом (как в меню и HUD).
const PANEL_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const PANEL_BORDER_COLOR: Color = Color(0.26, 0.28, 0.33, 1.0)
const PANEL_PADDING: float = 22.0
const ACCENT_COLOR: Color = Color(0.902, 0.494, 0.133) # #e67e22
const HOVER_ACCENT_COLOR: Color = Color(1.0, 0.62, 0.24) # #ff9e3d
const PRESSED_ACCENT_COLOR: Color = Color(0.72, 0.38, 0.09)
const BUTTON_BG_COLOR: Color = Color(0.15, 0.16, 0.20, 0.98)
const BUTTON_HOVER_BG_COLOR: Color = Color(0.21, 0.23, 0.28, 0.98)
const BUTTON_PRESSED_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const BUTTON_BORDER_COLOR: Color = Color(0.32, 0.34, 0.40, 1.0)
const BUTTON_TEXT_COLOR: Color = Color(0.93, 0.94, 0.96)
const BUTTON_DISABLED_BG_COLOR: Color = Color(0.12, 0.12, 0.14, 0.85)
const BUTTON_DISABLED_BORDER_COLOR: Color = Color(0.24, 0.25, 0.29, 0.9)
const BUTTON_DISABLED_TEXT_COLOR: Color = Color(0.45, 0.46, 0.50)
const PLAY_TEXT_COLOR: Color = Color(0.10, 0.08, 0.05)
## Кнопка удвоения шестерёнок за рекламу (видна, если за забег > 5 шестерёнок).
const DOUBLE_GEARS_MIN: int = 5
const DOUBLE_GEARS_BUTTON_TEXT: String = "▶ Забрать ×2 шестерёнок (Реклама)"
const DOUBLE_GEARS_BUTTON_FONT_SIZE: int = 18

var _survived_label: Label = null
var _gears_label: Label = null
var _revive_button: Button = null
var _double_button: Button = null
var _revive_used: bool = false
var _double_used: bool = false
var _revive_pending: bool = false
var _double_pending: bool = false
var _shown: bool = false


func _ready() -> void:
	# Экран должен работать во время паузы.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	_build_ui()
	if not YandexSDK.ad_finished.is_connected(_on_ad_finished):
		YandexSDK.ad_finished.connect(_on_ad_finished)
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

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	column.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(PANEL_PADDING))
	margin.add_theme_constant_override("margin_right", int(PANEL_PADDING))
	margin.add_theme_constant_override("margin_top", int(PANEL_PADDING))
	margin.add_theme_constant_override("margin_bottom", int(PANEL_PADDING))
	panel.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	var title: Label = Label.new()
	title.text = "Костёр разрушен"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	content.add_child(title)

	_survived_label = _make_stat_label(Color(0.93, 0.94, 0.96))
	content.add_child(_survived_label)
	_gears_label = _make_stat_label(GEARS_COLOR)
	content.add_child(_gears_label)

	_revive_button = _make_button("Второй шанс (Реклама)")
	_apply_accent_button_style(_revive_button)
	_revive_button.pressed.connect(_on_revive_pressed)
	content.add_child(_revive_button)

	_double_button = _make_button(DOUBLE_GEARS_BUTTON_TEXT)
	_double_button.add_theme_font_size_override("font_size", DOUBLE_GEARS_BUTTON_FONT_SIZE)
	_apply_accent_button_style(_double_button)
	_double_button.pressed.connect(_on_double_pressed)
	_double_button.visible = false
	content.add_child(_double_button)

	var menu_button: Button = _make_button("В главное меню")
	_apply_secondary_button_style(menu_button)
	menu_button.pressed.connect(_on_menu_pressed)
	content.add_child(menu_button)


# --- Оформление (StyleBoxFlat) ----------------------------------------------

func _make_panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_BG_COLOR
	style.border_color = PANEL_BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


func _make_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


## Вторичная кнопка: тёмно-графитовый фон и светлая рамка.
func _apply_secondary_button_style(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_button_style(BUTTON_BG_COLOR, BUTTON_BORDER_COLOR, 2))
	button.add_theme_stylebox_override("hover", _make_button_style(BUTTON_HOVER_BG_COLOR, ACCENT_COLOR.lightened(0.2), 2))
	button.add_theme_stylebox_override("pressed", _make_button_style(BUTTON_PRESSED_BG_COLOR, ACCENT_COLOR.darkened(0.1), 2))
	button.add_theme_stylebox_override("focus", _make_button_style(BUTTON_BG_COLOR, BUTTON_BORDER_COLOR, 2))
	button.add_theme_stylebox_override("disabled", _make_button_style(BUTTON_DISABLED_BG_COLOR, BUTTON_DISABLED_BORDER_COLOR, 2))
	button.add_theme_color_override("font_color", BUTTON_TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.88))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.65))
	button.add_theme_color_override("font_focus_color", BUTTON_TEXT_COLOR)
	button.add_theme_color_override("font_disabled_color", BUTTON_DISABLED_TEXT_COLOR)


## Акцентная кнопка: сплошная оранжевая заливка с тёмным текстом.
func _apply_accent_button_style(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_button_style(ACCENT_COLOR, ACCENT_COLOR.lightened(0.15), 2))
	button.add_theme_stylebox_override("hover", _make_button_style(HOVER_ACCENT_COLOR, HOVER_ACCENT_COLOR.lightened(0.2), 2))
	button.add_theme_stylebox_override("pressed", _make_button_style(PRESSED_ACCENT_COLOR, PRESSED_ACCENT_COLOR.darkened(0.15), 2))
	button.add_theme_stylebox_override("focus", _make_button_style(ACCENT_COLOR, ACCENT_COLOR.lightened(0.15), 2))
	button.add_theme_stylebox_override("disabled", _make_button_style(BUTTON_DISABLED_BG_COLOR, BUTTON_DISABLED_BORDER_COLOR, 2))
	button.add_theme_color_override("font_color", PLAY_TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", PLAY_TEXT_COLOR)
	button.add_theme_color_override("font_pressed_color", PLAY_TEXT_COLOR)
	button.add_theme_color_override("font_focus_color", PLAY_TEXT_COLOR)
	button.add_theme_color_override("font_disabled_color", BUTTON_DISABLED_TEXT_COLOR)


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
	_revive_button.disabled = _revive_used or _revive_pending
	_revive_button.text = "Второй шанс использован" if _revive_used else "Второй шанс (Реклама)"
	var can_double: bool = GameManager.run_gears > DOUBLE_GEARS_MIN and not _double_used
	_double_button.visible = can_double
	_double_button.disabled = _double_pending


func _on_revive_pressed() -> void:
	if _revive_used or _revive_pending or YandexSDK.is_ad_running():
		return
	_revive_pending = true
	_revive_button.disabled = true
	YandexSDK.show_rewarded_ad(_revive_after_ad)


## Вызывается SDK после полного просмотра рекламы (пауза дерева снимается в YandexSDK._end_ad).
func _revive_after_ad() -> void:
	_revive_pending = false
	_revive_used = true
	var fire: Campfire = get_tree().get_first_node_in_group(CAMPFIRE_GROUP) as Campfire
	if fire != null:
		_clear_enemies_near(fire.global_position)
		fire.revive(REVIVE_HP_RATIO)
	_shown = false
	visible = false
	get_tree().paused = false
	YandexSDK.gameplay_start()


## «Забрать ×2 шестерёнок»: показываем рекламу за вознаграждение.
func _on_double_pressed() -> void:
	if _double_used or _double_pending or YandexSDK.is_ad_running():
		return
	_double_pending = true
	_double_button.disabled = true
	YandexSDK.show_rewarded_ad(_double_after_ad)


## Реклама досмотрена: удваиваем заработанные за забег шестерёнки и сохраняем прогресс.
func _double_after_ad() -> void:
	_double_pending = false
	if _double_used:
		return
	_double_used = true
	var bonus: int = GameManager.run_gears
	if bonus > 0:
		GameManager.add_resource(GameManager.RES_GEARS, bonus)
		GameManager.save_progress()
	_refresh_stats()


## Реклама завершилась (успешно или нет): экран поражения остаётся на паузе,
## а при неудаче кнопки снова становятся доступны.
func _on_ad_finished(rewarded: bool) -> void:
	if not is_node_ready():
		return
	if visible:
		get_tree().paused = true
	if rewarded:
		return
	var needs_refresh: bool = false
	if _double_pending:
		_double_pending = false
		needs_refresh = true
	if _revive_pending:
		_revive_pending = false
		needs_refresh = true
	if needs_refresh and visible:
		_refresh_stats()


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
