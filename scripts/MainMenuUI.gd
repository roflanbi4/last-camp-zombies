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
const MAX_PANEL_WIDTH: float = 520.0
const EDGE_MARGIN: float = 24.0
const BUTTON_MIN_SIZE: Vector2 = Vector2(0.0, 56.0)
const TITLE_COLOR: Color = Color(1.0, 0.85, 0.45)
const GEARS_COLOR: Color = Color(1.0, 0.85, 0.35)
const BG_COLOR: Color = Color(0.05, 0.04, 0.04, 0.9)

## Подписи улучшений: [id, название, описание эффекта].
const UPGRADE_INFO: Array = [
	["start_wood_lvl", "Стартовое дерево", "+30 дерева в начале забега"],
	["campfire_hp_lvl", "Прочность костра", "+50 HP костра"],
	["global_damage_lvl", "Урон турелей", "+10% урона турелей"],
	["worker_speed_lvl", "Скорость рабочих", "+8% скорости рабочих"],
]

## Сигнал нажатия «ИГРАТЬ» (на случай, если нужна внешняя логика).
signal play_pressed

var _gears_label: Label = null
var _upgrade_buttons: Dictionary = {}
var _root: Control = null


func _ready() -> void:
	# Меню работает во время паузы; само дерево ставим на паузу до «ИГРАТЬ».
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build_ui()
	GameManager.gears_changed.connect(_on_gears_changed)
	GameManager.meta_upgrades_changed.connect(_on_meta_changed)
	_refresh_all()
	get_tree().paused = true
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

	# Центрированная колонка; ширина ограничена, чтобы не растягиваться на широких экранах.
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = EDGE_MARGIN
	center.offset_top = EDGE_MARGIN
	center.offset_right = -EDGE_MARGIN
	center.offset_bottom = -EDGE_MARGIN
	_root.add_child(center)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(MAX_PANEL_WIDTH, 0.0)
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)

	var title: Label = Label.new()
	title.text = TITLE_TEXT
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	column.add_child(title)

	_gears_label = Label.new()
	_gears_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gears_label.add_theme_font_size_override("font_size", 24)
	_gears_label.add_theme_color_override("font_color", GEARS_COLOR)
	column.add_child(_gears_label)

	var panel: PanelContainer = PanelContainer.new()
	column.add_child(panel)

	var upgrades_box: VBoxContainer = VBoxContainer.new()
	upgrades_box.add_theme_constant_override("separation", 8)
	panel.add_child(upgrades_box)

	var header: Label = Label.new()
	header.text = "Постоянная прокачка"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrades_box.add_child(header)

	for info in UPGRADE_INFO:
		var upgrade_id: String = info[0]
		var button: Button = Button.new()
		button.custom_minimum_size = BUTTON_MIN_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 18)
		button.pressed.connect(_on_upgrade_pressed.bind(upgrade_id))
		upgrades_box.add_child(button)
		_upgrade_buttons[upgrade_id] = button
		button.tooltip_text = info[2]

	var play_button: Button = Button.new()
	play_button.text = PLAY_TEXT
	play_button.custom_minimum_size = Vector2(0.0, 72.0)
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.add_theme_font_size_override("font_size", 28)
	play_button.pressed.connect(_on_play_pressed)
	column.add_child(play_button)


# --- Обновление текста ------------------------------------------------------

func _refresh_all() -> void:
	_gears_label.text = "Шестерёнки: %d" % GameManager.gears
	for info in UPGRADE_INFO:
		var upgrade_id: String = info[0]
		var lvl: int = int(GameManager.meta_upgrades.get(upgrade_id, 0))
		var cost: int = GameManager.get_meta_cost(upgrade_id)
		var button: Button = _upgrade_buttons[upgrade_id] as Button
		button.text = "%s  •  ур. %d  •  %d⚙" % [info[1], lvl, cost]
		button.disabled = GameManager.gears < cost


func _on_gears_changed(_gears: int) -> void:
	_refresh_all()


func _on_meta_changed(_upgrades: Dictionary) -> void:
	_refresh_all()


# --- Обработчики кнопок -----------------------------------------------------

func _on_upgrade_pressed(upgrade_id: String) -> void:
	GameManager.buy_meta_upgrade(upgrade_id)
	_refresh_all()


## Новый забег: обнуляем ресурсы, применяем мета-бонусы, перезапускаем цикл дня.
func _on_play_pressed() -> void:
	GameManager.start_new_run()
	DayNightManager.reset_cycle()
	visible = false
	get_tree().paused = false
	YandexSDK.gameplay_start()
	play_pressed.emit()
