class_name UpgradeCardUI
extends CanvasLayer
## Панель выбора улучшения между днями (рогалик-прогрессия).
##
## Корень сцены — CanvasLayer с process_mode = PROCESS_MODE_ALWAYS, чтобы кнопки
## работали при get_tree().paused = true. На day_started(wave) при wave > 1 игра
## ставится на паузу и показывается 3 случайные карточки из CARD_POOL.
## Интерфейс строится в коде, поэтому в сцене нужен только сам CanvasLayer со скриптом.

const CARDS_PER_OFFER: int = 3
const CARD_BUTTON_SIZE: Vector2 = Vector2(190.0, 170.0)

## Пул карточек: id должен совпадать с веткой match в GameManager.apply_upgrade_card().
const CARD_POOL: Array = [
	{"id": "turret_damage", "title": "Заточка стволов", "desc": "+20% урон турелей"},
	{"id": "barricade_hp", "title": "Укреплённые мешки", "desc": "+25% прочность баррикад"},
	{"id": "worker_speed", "title": "Бодрые рабочие", "desc": "+15% скорость рабочих"},
	{"id": "worker_capacity", "title": "Большие рюкзаки", "desc": "+2 вместимость рабочих"},
	{"id": "player_speed", "title": "Лёгкие ботинки", "desc": "+10% скорость бега игрока"},
	{"id": "gather_bonus", "title": "Острые инструменты", "desc": "+1 ресурс за каждую добычу"},
	{"id": "salvage", "title": "Склад металлолома", "desc": "Сразу +30 дерева и +15 металлолома"},
	{"id": "grenade_module", "title": "Гранатомёт", "desc": "Активный модуль: граната"},
	{"id": "drone_module", "title": "Разведдрон", "desc": "Активный модуль: дрон"},
]

var _root: Control = null
var _buttons: Array[Button] = []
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
	for i in _buttons.size():
		var btn: Button = _buttons[i]
		if i < _offer.size():
			var data: Dictionary = _offer[i]
			btn.text = "%s\n\n%s" % [str(data["title"]), str(data["desc"])]
			btn.disabled = false
			btn.visible = true
		else:
			btn.visible = false


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Выбери улучшение"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	for i in CARDS_PER_OFFER:
		var btn: Button = Button.new()
		btn.custom_minimum_size = CARD_BUTTON_SIZE
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(_on_card_pressed.bind(i))
		row.add_child(btn)
		_buttons.append(btn)
