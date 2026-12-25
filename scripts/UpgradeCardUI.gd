class_name UpgradeCardUI
extends CanvasLayer
## Панель выбора улучшения между днями (рогалик-прогрессия).
##
## Корень сцены — CanvasLayer с process_mode = PROCESS_MODE_ALWAYS, чтобы кнопки
## работали при get_tree().paused = true. На day_started(wave) при wave > 1 игра
## ставится на паузу и показывается 3 случайные карточки из CARD_POOL.
## Интерфейс строится в коде, поэтому в сцене нужен только сам CanvasLayer со скриптом.

const CARDS_PER_OFFER: int = 3
const CARD_SIZE: Vector2 = Vector2(230.0, 250.0)
const REROLL_TEXT: String = "Перебросить карточки (Реклама)"

## Оформление: тёмная подложка на весь экран и тёмно-графитовые панели/карточки.
const DIM_COLOR: Color = Color(0.03, 0.04, 0.06, 0.82)
const PANEL_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const PANEL_BORDER_COLOR: Color = Color(0.26, 0.28, 0.33, 1.0)
const CARD_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const CARD_BG_HOVER_COLOR: Color = Color(0.16, 0.18, 0.22, 0.98)
const CARD_BG_PRESSED_COLOR: Color = Color(0.09, 0.10, 0.13, 0.98)
const CARD_CORNER_RADIUS: int = 10
const CARD_BORDER_WIDTH: int = 3
const TITLE_COLOR: Color = Color(1.0, 0.88, 0.55)
const CARD_TITLE_COLOR: Color = Color(0.96, 0.96, 0.98)
const CARD_DESC_COLOR: Color = Color(0.72, 0.75, 0.80)
const SEPARATOR_ALPHA: float = 0.55
## Акцентные цвета категорий карточек и кнопки реролла.
const CATEGORY_WEAPON_COLOR: Color = Color(0.902, 0.494, 0.133) # #e67e22 — оружие/модули
const CATEGORY_ECONOMY_COLOR: Color = Color(0.180, 0.800, 0.443) # #2ecc71 — экономика
const CATEGORY_DEFENSE_COLOR: Color = Color(0.204, 0.596, 0.859) # #3498db — защита
const ACCENT_COLOR: Color = Color(0.902, 0.494, 0.133) # #e67e22
## Эмодзи-иконки категорий.
const ICON_WEAPON: String = "⚔"
const ICON_ECONOMY: String = "✦"
const ICON_DEFENSE: String = "◈"

## Пул карточек: id должен совпадать с веткой match в GameManager.apply_upgrade_card().
## icon/category задают эмодзи-иконку и цвет рамки карточки.
const CARD_POOL: Array = [
	{"id": "turret_damage", "title": "Заточка стволов", "desc": "+20% урон турелей", "icon": ICON_WEAPON, "category": "weapon"},
	{"id": "barricade_hp", "title": "Укреплённые мешки", "desc": "+25% прочность баррикад", "icon": ICON_DEFENSE, "category": "defense"},
	{"id": "worker_speed", "title": "Бодрые рабочие", "desc": "+15% скорость рабочих", "icon": ICON_ECONOMY, "category": "economy"},
	{"id": "worker_capacity", "title": "Большие рюкзаки", "desc": "+2 вместимость рабочих", "icon": ICON_ECONOMY, "category": "economy"},
	{"id": "player_speed", "title": "Лёгкие ботинки", "desc": "+10% скорость бега игрока", "icon": ICON_WEAPON, "category": "weapon"},
	{"id": "gather_bonus", "title": "Острые инструменты", "desc": "+1 ресурс за каждую добычу", "icon": ICON_ECONOMY, "category": "economy"},
	{"id": "salvage", "title": "Склад металлолома", "desc": "Сразу +30 дерева и +15 металлолома", "icon": ICON_ECONOMY, "category": "economy"},
	{"id": "grenade_module", "title": "Гранатомёт", "desc": "Активный модуль: граната", "icon": ICON_WEAPON, "category": "weapon"},
	{"id": "drone_module", "title": "Разведдрон", "desc": "Активный модуль: дрон", "icon": ICON_WEAPON, "category": "weapon"},
	# --- Карточки-синергии (меняют правила игры) ---
	{"id": "incendiary_ammo", "title": "Зажигательные патроны", "desc": "Пулемёт поджигает зомби: 5 урона/с в течение 3 с", "icon": ICON_WEAPON, "category": "weapon"},
	{"id": "scavenger_magnet", "title": "Магнит мусорщика", "desc": "×2 радиус добычи ресурсов и сбора шестерёнок", "icon": ICON_ECONOMY, "category": "economy"},
	{"id": "campfire_shockwave", "title": "Шоковая волна", "desc": "Костёр раз в 10 с отбрасывает зомби (160 px)", "icon": ICON_DEFENSE, "category": "defense"},
	{"id": "double_hire", "title": "Двойной наём", "desc": "Рабочие нанимаются по 2 по цене одного", "icon": ICON_ECONOMY, "category": "economy"},
]

var _root: Control = null
var _cards: Array[Button] = []
var _card_icon_labels: Array[Label] = []
var _card_title_labels: Array[Label] = []
var _card_desc_labels: Array[Label] = []
var _card_separators: Array[ColorRect] = []
var _reroll_button: Button = null
var _offer: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_ui()
	_root.visible = false
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)


## Перевыбирает карточки текущего предложения (точка входа под рекламу за вознаграждение).
func reroll_cards() -> void:
	if not _root.visible:
		return
	_offer = _pick_cards()
	_refresh_buttons()
	# Панель выбора показывается на паузе; после рекламы дерево снимается с паузы.
	get_tree().paused = true


## Кнопка «Перебросить карточки (Реклама)»: показывает рекламу, затем перебрасывает карточки.
func _on_reroll_pressed() -> void:
	if not _root.visible:
		return
	YandexSDK.show_rewarded_ad(_on_reroll_rewarded)


## Колбэк после досмотра рекламы: новые карточки и возврат на паузу (YandexSDK её снимает).
func _on_reroll_rewarded() -> void:
	reroll_cards()
	if _root.visible:
		get_tree().paused = true


func is_offer_visible() -> bool:
	return _root.visible


func _on_day_started(wave: int) -> void:
	if wave <= 1 or _root.visible:
		return
	_offer = _pick_cards()
	_refresh_buttons()
	_root.visible = true
	get_tree().paused = true


func _on_card_pressed(index: int) -> void:
	if index < 0 or index >= _offer.size():
		return
	var card_id: String = str(_offer[index]["id"])
	GameManager.apply_upgrade_card(card_id)
	_root.visible = false
	get_tree().paused = false


## Выбирает до CARDS_PER_OFFER разных доступных карточек (модули не повторяются).
func _pick_cards() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for entry in CARD_POOL:
		var data: Dictionary = entry as Dictionary
		if GameManager.is_upgrade_available(str(data["id"])):
			candidates.append(data)
	candidates.shuffle()
	var result: Array[Dictionary] = []
	for i in mini(CARDS_PER_OFFER, candidates.size()):
		result.append(candidates[i])
	return result


func _refresh_buttons() -> void:
	for i in _cards.size():
		var card: Button = _cards[i]
		if i < _offer.size():
			var data: Dictionary = _offer[i]
			var category: String = str(data.get("category", "weapon"))
			var accent: Color = _category_color(category)
			_card_icon_labels[i].text = str(data.get("icon", ICON_WEAPON))
			_card_title_labels[i].text = str(data["title"])
			_card_desc_labels[i].text = str(data["desc"])
			_card_separators[i].color = Color(accent.r, accent.g, accent.b, SEPARATOR_ALPHA)
			_apply_card_styles(card, accent)
			card.disabled = false
			card.visible = true
		else:
			card.visible = false


## Цвет рамки/акцента карточки по её категории.
func _category_color(category: String) -> Color:
	match category:
		"economy":
			return CATEGORY_ECONOMY_COLOR
		"defense":
			return CATEGORY_DEFENSE_COLOR
		_:
			return CATEGORY_WEAPON_COLOR


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Выбери улучшение"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 4)
	vbox.add_child(title)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	for i in CARDS_PER_OFFER:
		var card: Button = _make_card(i)
		row.add_child(card)
		_cards.append(card)

	_reroll_button = Button.new()
	_reroll_button.text = REROLL_TEXT
	_reroll_button.custom_minimum_size = Vector2(0.0, 52.0)
	_reroll_button.focus_mode = Control.FOCUS_NONE
	_reroll_button.add_theme_font_size_override("font_size", 20)
	_apply_accent_button_style(_reroll_button)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	vbox.add_child(_reroll_button)


## Карточка — кнопка на весь размер с вложенной вёрсткой (иконка, заголовок, разделитель,
## описание). Дочерние элементы не перехватывают мышь, клик идёт в саму кнопку.
func _make_card(index: int) -> Button:
	var card: Button = Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(_on_card_pressed.bind(index))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var icon_label: Label = Label.new()
	icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_label.add_theme_font_size_override("font_size", 44)
	icon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon_label)

	var title_label: Label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 19)
	title_label.add_theme_color_override("font_color", CARD_TITLE_COLOR)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title_label)

	var separator: ColorRect = ColorRect.new()
	separator.custom_minimum_size = Vector2(0.0, 2.0)
	separator.color = Color(1.0, 1.0, 1.0, SEPARATOR_ALPHA)
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(separator)

	var desc_label: Label = Label.new()
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_label.add_theme_font_size_override("font_size", 16)
	desc_label.add_theme_color_override("font_color", CARD_DESC_COLOR)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(desc_label)

	_card_icon_labels.append(icon_label)
	_card_title_labels.append(title_label)
	_card_desc_labels.append(desc_label)
	_card_separators.append(separator)
	return card


## Стили карточки под её категорию: толстая цветная рамка 3 px, скругление 10 px,
## подсветка и лёгкое свечение при наведении.
func _apply_card_styles(card: Button, accent: Color) -> void:
	card.add_theme_stylebox_override("normal", _make_card_style(CARD_BG_COLOR, accent, CARD_BORDER_WIDTH, false))
	card.add_theme_stylebox_override("hover", _make_card_style(CARD_BG_HOVER_COLOR, accent.lightened(0.25), CARD_BORDER_WIDTH + 1, true))
	card.add_theme_stylebox_override("pressed", _make_card_style(CARD_BG_PRESSED_COLOR, accent.darkened(0.1), CARD_BORDER_WIDTH, false))
	card.add_theme_stylebox_override("focus", _make_card_style(CARD_BG_COLOR, accent, CARD_BORDER_WIDTH, false))
	card.add_theme_stylebox_override("disabled", _make_card_style(CARD_BG_COLOR, accent.darkened(0.4), CARD_BORDER_WIDTH, false))


func _make_card_style(bg: Color, border: Color, border_width: int, glow: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(CARD_CORNER_RADIUS)
	style.set_content_margin_all(0.0)
	if glow:
		style.shadow_color = Color(border.r, border.g, border.b, 0.35)
		style.shadow_size = 8
	return style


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


## Контрастная кнопка с оранжевой рамкой (кнопка реролла).
func _apply_accent_button_style(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _make_button_style(Color(0.24, 0.14, 0.06, 0.98), ACCENT_COLOR, 2))
	button.add_theme_stylebox_override("hover", _make_button_style(Color(0.36, 0.20, 0.08, 0.98), ACCENT_COLOR.lightened(0.25), 2))
	button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.18, 0.10, 0.04, 0.98), ACCENT_COLOR.darkened(0.15), 2))
	button.add_theme_stylebox_override("focus", _make_button_style(Color(0.24, 0.14, 0.06, 0.98), ACCENT_COLOR, 2))
	button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.14, 0.14, 0.16, 0.9), Color(0.35, 0.36, 0.40), 2))
	button.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.70))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.92, 0.78))
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.60))


func _make_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style
