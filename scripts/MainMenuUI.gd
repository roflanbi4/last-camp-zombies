class_name MainMenuUI
extends CanvasLayer
## Главное меню (CanvasLayer): строится полностью в коде, без дочерних узлов в .tscn.
##
## Название игры, счётчик шестерёнок и 4 кнопки постоянной мета-прокачки (уровень и цена).
## Кнопка «ИГРАТЬ» сбрасывает забег, запускает волну 1 и скрывает меню.
## Пока меню открыто, дерево на паузе (игра не идёт).
##
## Зависимости: автолоады GameManager, DayNightManager, YandexSDK.

const TITLE_TEXT: String = "Последний Костер: Зомби Оборона"
const PLAY_TEXT: String = "ИГРАТЬ"
## Компактная вёрстка меню: колонка по центру экрана, блок «Цели + прокачка»
## прокручивается в ScrollContainer, а крупная кнопка «ИГРАТЬ» закреплена внизу
## и видна при любом разрешении.
const MAX_PANEL_WIDTH: float = 560.0
const EDGE_MARGIN: float = 16.0
const COLUMN_SEPARATION: int = 8
const TITLE_FONT_SIZE: int = 30
const GEARS_FONT_SIZE: int = 20
const RECORD_FONT_SIZE: int = 16
const UPGRADE_HEADER_FONT_SIZE: int = 18
const UPGRADE_BUTTON_FONT_SIZE: int = 14
const UPGRADE_BOX_SEPARATION: int = 6
## Высота кнопки постоянной прокачки (уменьшена с 56 до 36 px) и кнопки «ИГРАТЬ».
const BUTTON_MIN_SIZE: Vector2 = Vector2(0.0, 36.0)
const PLAY_BUTTON_HEIGHT: float = 72.0
const PLAY_BUTTON_FONT_SIZE: int = 30
const TITLE_COLOR: Color = Color(1.0, 0.85, 0.45)
const GEARS_COLOR: Color = Color(1.0, 0.85, 0.35)
const RECORD_COLOR: Color = Color(0.78, 0.84, 0.92)
## Формат строки рекорда пережитых волн в главном меню.
const RECORD_TEXT_FORMAT: String = "Рекорд: Волна %d"
const RECORD_EMPTY_TEXT: String = "Рекорд: —"
## Тёмно-графитовая палитра с оранжевым акцентом (как в HUD и карточках).
const BG_COLOR: Color = Color(0.03, 0.04, 0.06, 0.9)
const PANEL_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const PANEL_BORDER_COLOR: Color = Color(0.26, 0.28, 0.33, 1.0)
const PANEL_PADDING: float = 12.0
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

## Подписи улучшений: [id, название, описание эффекта].
const UPGRADE_INFO: Array = [
	["start_wood_lvl", "Стартовое дерево", "+30 дерева в начале забега"],
	["campfire_hp_lvl", "Прочность костра", "+50 HP костра"],
	["global_damage_lvl", "Урон турелей", "+10% урона турелей"],
	["worker_speed_lvl", "Скорость рабочих", "+8% скорости рабочих"],
	["hero_capacity_lvl", "Рюкзак героя", "+3 вместимости рюкзака"],
	["start_scrap_lvl", "Стартовый лом", "+5 лома в начале забега"],
	["player_speed_lvl", "Скорость бега", "+6% скорости игрока"],
	["ability_cooldown_lvl", "Перезарядка навыков", "-8% КД рывка и гранаты"],
	["campfire_armor_lvl", "Укрепление Костра", "-8% урона по Костру (макс. 5 ур.)"],
]

## Сигнал нажатия «ИГРАТЬ» (на случай, если нужна внешняя логика).
signal play_pressed

## Стиль компактного блока мини-целей под строкой рекорда.
const ACHIEVEMENTS_PANEL_BG_COLOR: Color = Color(0.09, 0.10, 0.13, 0.98)
const ACHIEVEMENTS_PADDING: float = 8.0
const ACHIEVEMENTS_FONT_SIZE: int = 13
const ACHIEVEMENTS_DONE_COLOR: Color = Color(0.55, 1.0, 0.60)

var _gears_label: Label = null
var _best_wave_label: Label = null
var _achievement_labels: Dictionary = {}
var _upgrade_buttons: Dictionary = {}
var _root: Control = null


func _ready() -> void:
	# Меню работает во время паузы; само дерево ставим на паузу до «ИГРАТЬ».
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build_ui()
	GameManager.gears_changed.connect(_on_gears_changed)
	GameManager.meta_upgrades_changed.connect(_on_meta_changed)
	GameManager.achievements_changed.connect(_on_achievements_changed)
	_refresh_all()
	# Авто-старт нового забега (кнопка «Перезапустить» в окне паузы).
	if GameManager.consume_auto_start():
		_on_play_pressed()
		return
	get_tree().paused = true
	# Главное меню построено и показано — сообщаем Яндексу, что игра загрузилась.
	YandexSDK.game_ready()
	YandexSDK.gameplay_ready()


## Показать меню снова (например, после поражения без перезагрузки сцены).
func show_menu() -> void:
	_refresh_all()
	visible = true
	get_tree().paused = true
	YandexSDK.gameplay_stop()


# --- Построение интерфейса --------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg: ColorRect = ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# Колонка во весь экран: заголовок и счётчики сверху, прокручиваемый блок
	# «Цели + Постоянная прокачка» посередине, кнопка «ИГРАТЬ» — всегда внизу.
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "MenuColumn"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = EDGE_MARGIN
	column.offset_top = EDGE_MARGIN
	column.offset_right = -EDGE_MARGIN
	column.offset_bottom = -EDGE_MARGIN
	column.add_theme_constant_override("separation", COLUMN_SEPARATION)
	_root.add_child(column)

	var title: Label = Label.new()
	title.text = TITLE_TEXT
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	column.add_child(title)

	_gears_label = Label.new()
	_gears_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gears_label.add_theme_font_size_override("font_size", GEARS_FONT_SIZE)
	_gears_label.add_theme_color_override("font_color", GEARS_COLOR)
	column.add_child(_gears_label)

	_best_wave_label = Label.new()
	_best_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_best_wave_label.add_theme_font_size_override("font_size", RECORD_FONT_SIZE)
	_best_wave_label.add_theme_color_override("font_color", RECORD_COLOR)
	column.add_child(_best_wave_label)

	# Прокручиваемая середина занимает всё свободное место (SIZE_EXPAND_FILL),
	# поэтому при низком окне сжимается она, а не кнопка «ИГРАТЬ».
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "MenuScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "MenuContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", COLUMN_SEPARATION)
	scroll.add_child(content)

	content.add_child(_build_achievements_block())

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	panel.custom_minimum_size = Vector2(MAX_PANEL_WIDTH, 0.0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(panel)

	var upgrades_box: VBoxContainer = VBoxContainer.new()
	upgrades_box.add_theme_constant_override("separation", UPGRADE_BOX_SEPARATION)
	panel.add_child(upgrades_box)

	var header: Label = Label.new()
	header.text = "Постоянная прокачка"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", UPGRADE_HEADER_FONT_SIZE)
	header.add_theme_color_override("font_color", TITLE_COLOR)
	upgrades_box.add_child(header)

	for info in UPGRADE_INFO:
		var upgrade_id: String = info[0]
		var button: Button = Button.new()
		button.custom_minimum_size = BUTTON_MIN_SIZE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.add_theme_font_size_override("font_size", UPGRADE_BUTTON_FONT_SIZE)
		_apply_secondary_button_style(button)
		button.pressed.connect(_on_upgrade_pressed.bind(upgrade_id))
		upgrades_box.add_child(button)
		_upgrade_buttons[upgrade_id] = button
		button.tooltip_text = info[2]

	# Главная кнопка «ИГРАТЬ» вне прокрутки: всегда крупная, яркая и полностью
	# видимая по центру внизу экрана при любом разрешении.
	var play_button: Button = Button.new()
	play_button.name = "PlayButton"
	play_button.text = PLAY_TEXT
	play_button.custom_minimum_size = Vector2(MAX_PANEL_WIDTH, PLAY_BUTTON_HEIGHT)
	play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.add_theme_font_size_override("font_size", PLAY_BUTTON_FONT_SIZE)
	_apply_accent_button_style(play_button)
	play_button.pressed.connect(_on_play_pressed)
	column.add_child(play_button)


## Компактный блок из 3 мини-целей (достижений) под строкой рекорда.
func _build_achievements_block() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AchievementsPanel"
	panel.custom_minimum_size = Vector2(MAX_PANEL_WIDTH, 0.0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _make_achievements_style())
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var header: Label = Label.new()
	header.text = "Цели"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", ACHIEVEMENTS_FONT_SIZE + 2)
	header.add_theme_color_override("font_color", TITLE_COLOR)
	box.add_child(header)
	for info in GameManager.ACHIEVEMENTS_INFO:
		var data: Dictionary = info as Dictionary
		var ach_id: String = str(data["id"])
		var label: Label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", ACHIEVEMENTS_FONT_SIZE)
		label.add_theme_color_override("font_color", RECORD_COLOR)
		box.add_child(label)
		_achievement_labels[ach_id] = label
	return panel


func _make_achievements_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = ACHIEVEMENTS_PANEL_BG_COLOR
	style.border_color = PANEL_BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(ACHIEVEMENTS_PADDING)
	return style


## Обновляет текст 3 целей: прогресс текущего забега или отметка выполнения.
func _refresh_achievements() -> void:
	for info in GameManager.ACHIEVEMENTS_INFO:
		var data: Dictionary = info as Dictionary
		var ach_id: String = str(data["id"])
		var label: Label = _achievement_labels.get(ach_id) as Label
		if label == null:
			continue
		var title: String = str(data["title"])
		var reward: int = int(data["reward"])
		if GameManager.is_achievement_completed(ach_id):
			label.text = "%s — выполнено (+%d шест.)" % [title, reward]
			label.add_theme_color_override("font_color", ACHIEVEMENTS_DONE_COLOR)
		else:
			var target: int = int(data["target"])
			var progress: int = mini(GameManager.get_achievement_progress(ach_id), target)
			label.text = "%s (%d/%d) · +%d шест." % [title, progress, target, reward]
			label.add_theme_color_override("font_color", RECORD_COLOR)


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
	style.set_content_margin_all(PANEL_PADDING)
	return style


func _make_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


## Вторичная кнопка: тёмно-графитовый фон и светлая рамка (кнопки прокачки).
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


## Акцентная кнопка «ИГРАТЬ»: сплошная оранжевая заливка с тёмным текстом.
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


# --- Обновление текста ------------------------------------------------------

func _refresh_all() -> void:
	_gears_label.text = "Шестерёнки: %d" % GameManager.gears
	if _best_wave_label != null:
		if GameManager.best_wave > 0:
			_best_wave_label.text = RECORD_TEXT_FORMAT % GameManager.best_wave
		else:
			_best_wave_label.text = RECORD_EMPTY_TEXT
	for info in UPGRADE_INFO:
		var upgrade_id: String = info[0]
		var lvl: int = int(GameManager.meta_upgrades.get(upgrade_id, 0))
		var cost: int = GameManager.get_meta_cost(upgrade_id)
		var button: Button = _upgrade_buttons[upgrade_id] as Button
		var max_lvl: int = GameManager.get_meta_max_level(upgrade_id)
		if max_lvl > 0 and lvl >= max_lvl:
			# Ограниченное улучшение на максимуме — кнопка заблокирована.
			button.text = "%s  •  ур. %d/%d  •  МАКС" % [info[1], lvl, max_lvl]
			button.disabled = true
		else:
			button.text = "%s  •  ур. %d  •  %d шест." % [info[1], lvl, cost]
			button.disabled = GameManager.gears < cost
	_refresh_achievements()


func _on_gears_changed(_gears: int) -> void:
	_refresh_all()


func _on_meta_changed(_upgrades: Dictionary) -> void:
	_refresh_all()


func _on_achievements_changed(_achievements: Dictionary) -> void:
	_refresh_all()


# --- Обработчики кнопок -----------------------------------------------------

func _on_upgrade_pressed(upgrade_id: String) -> void:
	GameManager.buy_meta_upgrade(upgrade_id)
	_refresh_all()


## Новый забег: обнуляем ресурсы, применяем мета-бонусы, перезапускаем цикл дня.
func _on_play_pressed() -> void:
	# Цены построек (турели, баррикады, рабочие) сбрасываются к стартовым
	# при каждом новом забеге (в т.ч. после паузы/поражения).
	BuildZone.reset_build_counts()
	GameManager.start_new_run()
	DayNightManager.reset_cycle()
	visible = false
	get_tree().paused = false
	YandexSDK.gameplay_start()
	play_pressed.emit()
