class_name BuildZone
extends Area2D
## Универсальная зона постройки лагеря.
##
## Пока Player стоит внутри (маска = слой 2, Player), по Timer (0.1с) плавно
## списывает по 1 единице ресурса из GameManager через spend_resources().
## Оплата независимая: сначала пробуем списать wood, а если дерева не осталось
## или его не хватает — в тот же такт принимаем scrap (даже при 0 дерева).
## По завершении оплаты: спавнит target_scene в родителя, увеличивает общий
## счётчик построек этого типа. Для is_one_time = true (стены, турели, ловушки)
## зона НЕ исчезает, а переходит в режим улучшения этого здания (Ур. 2, Ур. 3...):
## цена растёт ×1.6 за уровень, урон турелей +25% за уровень, HP баррикады +40%.
## Для is_one_time = false (палатка рабочих) зона сбрасывает прогресс для
## повторного найма.
##
## Цена растёт по формуле: cost = base_cost * pow(cost_multiplier, build_count).
## В режиме улучшения: cost = base_cost * pow(cost_multiplier, build_count - 1)
##                             * pow(1.6, building_level).
## Группа: "build_zone" (добавляется в _ready).

## Маска: слой 2 (Player) => бит 2 — реагируем на игрока и рабочих.
const PLAYER_LAYER_BIT: int = 2
const BUILD_ZONE_GROUP: String = "build_zone"

## Интервал плавного списания ресурсов, сек.
const PAY_INTERVAL: float = 0.1
## Множитель цены за каждый следующий уровень улучшения построенного здания.
const UPGRADE_COST_MULTIPLIER: float = 1.6
## Прирост урона турели за уровень улучшения (+25%).
const TURRET_DAMAGE_UPGRADE: float = 0.25
## Прирост максимального HP баррикады за уровень улучшения (+40%).
const BARRICADE_HP_UPGRADE: float = 0.4
## Прирост эффективности прочих построек (ловушка/мастерская) за уровень (+25%).
const SUPPORT_UPGRADE: float = 0.25
## Во сколько раз расширяется зона (CollisionShape2D) при переходе в режим
## улучшения: построенное здание (например, Workshop) не должно мешать игроку
## свободно стоять внутри зоны апгрейда.
const UPGRADE_ZONE_RADIUS_MULTIPLIER: float = 1.35
## Смещение подписи над центром зоны постройки (выше иконки здания), px.
const LABEL_OFFSET_Y: float = -64.0
## Размер шрифта подписи, px (компактно, чтобы подписи соседних зон не пересекались).
const LABEL_FONT_SIZE: int = 13
## Размер тёмной обводки шрифта подписи, px (чтобы текст читался на любом фоне).
const LABEL_OUTLINE_SIZE: int = 3
## Цвет обводки шрифта подписи (тёмная, почти чёрная).
const LABEL_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.9)
## Громкость звука завершения постройки, дБ.
const BUILD_SOUND_DB: float = -4.0
## Слой плоского наземного объекта: рамка слота под персонажами (z = 0).
const FLAT_GROUND_Z_INDEX: int = -5
## Прозрачность подписи апгрейда уже построенного здания, пока игрок не в зоне.
const UPGRADE_LABEL_IDLE_ALPHA: float = 0.65
## Прозрачность подписи, когда игрок подошёл к зоне (или здание ещё не построено).
const UPGRADE_LABEL_ACTIVE_ALPHA: float = 1.0

## Общий на процесс счётчик построек по типу (ключ — building_name).
## Нужен, чтобы одна и та же постройка дорожала при повторных возведениях.
static var _build_counts: Dictionary[String, int] = {}

## Отображаемое имя постройки (например, "barricade", "turret", "worker").
@export var building_name: String = "barricade"
## Базовая стоимость в wood за первое возведение.
@export var base_wood_cost: int = 10
## Базовая стоимость в scrap за первое возведение.
@export var base_scrap_cost: int = 0
## Множитель удорожания за каждую уже построенную единицу этого типа.
@export var cost_multiplier: float = 1.25
## Сцена, которая будет заспавнена по завершении оплаты.
@export var target_scene: PackedScene = null
## true  — зона одноразовая (после постройки исчезает).
## false — зона многоразовая (сбрасывает прогресс для повторного найма).
@export var is_one_time: bool = true

## Сколько wood уже оплачено в текущей постройке.
var _paid_wood: int = 0
## Сколько scrap уже оплачено в текущей постройке.
var _paid_scrap: int = 0
var _is_completed: bool = false
var _player_inside: bool = false
## Текущий уровень построенного здания (0 — ещё не построено, 1 — базовое).
var _building_level: int = 0
## Ссылка на построенный экземпляр (для улучшения в режиме улучшения).
var _built_instance: Node = null
var _pay_timer: Timer = null
var _label: Label = null
## Рамка слота постройки (спрайт build_pad), ночью полностью скрывается.
var _pad_sprite: Sprite2D = null
## Зона уже расширена для режима улучшения (чтобы не масштабировать повторно).
var _zone_expanded: bool = false


func _ready() -> void:
	# Плоский наземный объект: персонажи ходят поверх рамки слота.
	z_index = FLAT_GROUND_Z_INDEX
	# Ловим только игроков и рабочих (слой 2).
	collision_mask = PLAYER_LAYER_BIT
	add_to_group(BUILD_ZONE_GROUP)
	_label = _find_label()
	_pad_sprite = _find_pad_sprite()
	_setup_label_layout()
	_pay_timer = _setup_timer()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if not DayNightManager.night_started.is_connected(_on_night_started):
		DayNightManager.night_started.connect(_on_night_started)
	if not DayNightManager.day_started.is_connected(_on_day_started):
		DayNightManager.day_started.connect(_on_day_started)
	# Если зона появилась уже ночью — сразу скрываем слот.
	_apply_phase_visibility(DayNightManager.get_phase_name() == DayNightManager.PHASE_NIGHT_NAME)
	_refresh_label()


## Поднимает подпись над центром зоны постройки (y = LABEL_OFFSET_Y = -64, центр
## по X) и добавляет тёмную обводку шрифта, чтобы текст не наезжал на иконку здания.
func _setup_label_layout() -> void:
	if _label == null:
		return
	# Ширину берём из самого Label (или минимально необходимой), чтобы
	# отцентрировать текст относительно зоны по X.
	var label_width: float = _label.size.x
	if label_width <= 0.0:
		label_width = maxf(_label.get_minimum_size().x, 0.0)
	_label.position = Vector2(-label_width * 0.5, LABEL_OFFSET_Y)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	_label.add_theme_constant_override("outline_size", LABEL_OUTLINE_SIZE)
	_label.add_theme_color_override("font_outline_color", LABEL_OUTLINE_COLOR)


## Общий счётчик построек указанного типа (для пересчёта цены).
func get_build_count() -> int:
	var count: int = _build_counts.get(building_name, 0)
	return count


## Полная стоимость текущего уровня в wood.
func get_wood_cost() -> int:
	return roundi(float(base_wood_cost) * _cost_scale())


## Полная стоимость текущего уровня в scrap.
func get_scrap_cost() -> int:
	return roundi(float(base_scrap_cost) * _cost_scale())


## Множитель цены: до постройки — рост от общего счётчика построек,
## в режиме улучшения — ×1.6 за каждый следующий уровень этого здания.
func _cost_scale() -> float:
	var count: int = get_build_count()
	if _building_level > 0:
		var base_scale: float = pow(cost_multiplier, float(maxi(count - 1, 0)))
		return base_scale * pow(UPGRADE_COST_MULTIPLIER, float(_building_level))
	return pow(cost_multiplier, float(count))


func get_paid_wood() -> int:
	return _paid_wood


func get_paid_scrap() -> int:
	return _paid_scrap


func is_completed() -> bool:
	return _is_completed


## Текущий уровень построенного здания (0 — ещё не построено, 1 — базовое).
func get_building_level() -> int:
	return _building_level


## true, если зона уже построила здание и теперь предлагает его улучшение.
func is_upgrade_mode() -> bool:
	return _building_level > 0


## Уровень, который будет получен после следующей оплаты (1 — первая постройка).
func get_next_level() -> int:
	return _building_level + 1


## Построенный экземпляр (null, пока здание не возведено).
func get_built_instance() -> Node:
	return _built_instance


# --- Зона / таймер ----------------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	# Платит только игрок (рабочие игнорируются).
	if not (body is Player):
		return
	_player_inside = true
	# Игрок подошёл — подпись апгрейда становится полностью яркой (1.0).
	_apply_label_alpha()
	if not _is_completed and _pay_timer != null:
		_pay_timer.start()


func _on_body_exited(body: Node2D) -> void:
	if not (body is Player):
		return
	_player_inside = false
	# Игрок ушёл — подпись апгрейда снова приглушается (0.65).
	_apply_label_alpha()
	if _pay_timer != null:
		_pay_timer.stop()


## Один тик оплаты: списывает не более 1 единицы ресурса за такт.
## Оплата независимая: если дерево ещё нужно и оно есть — списываем дерево;
## иначе (дерева нет или оно уже оплачено) в тот же такт списываем лом.
func _on_pay_tick() -> void:
	if _is_completed:
		return
	# Подстраховка: если игрок уже вышел между тиками — останавливаемся.
	if not _player_inside:
		if _pay_timer != null:
			_pay_timer.stop()
		return
	var paid_something: bool = false
	if _paid_wood < get_wood_cost() and GameManager.spend_resources(1, 0):
		_paid_wood += 1
		paid_something = true
	elif _paid_scrap < get_scrap_cost() and GameManager.spend_resources(0, 1):
		_paid_scrap += 1
		paid_something = true
	if paid_something:
		_refresh_label()
	# Вся стоимость собрана.
	if _paid_wood >= get_wood_cost() and _paid_scrap >= get_scrap_cost():
		_complete()


# --- Завершение постройки ---------------------------------------------------

func _complete() -> void:
	_is_completed = true
	SoundManager.play("build", BUILD_SOUND_DB)
	if _pay_timer != null:
		_pay_timer.stop()
	if _building_level <= 0:
		# Первое возведение здания.
		_built_instance = _spawn_building()
		_register_build()
		if is_one_time:
			# Зона не исчезает: переходим в режим улучшения этого здания.
			_building_level = 1
			_enter_upgrade_mode()
		else:
			# Многоразовая зона (найм рабочих): сбрасываем прогресс.
			_built_instance = null
			_reset_progress()
		return
	# Режим улучшения: повышаем уровень построенного здания и применяем бонус.
	_building_level += 1
	_apply_building_upgrade()
	_enter_upgrade_mode()


## Спавнит целевую сцену в родителя зоны на её позиции. Возвращает экземпляр.
func _spawn_building() -> Node:
	if target_scene == null:
		push_warning("BuildZone '%s': target_scene не назначена." % building_name)
		return null
	var target_parent: Node = get_parent()
	if target_parent == null:
		push_warning("BuildZone '%s': нет родителя для спавна." % building_name)
		return null
	var instance: Node = target_scene.instantiate()
	if instance is Node2D:
		(instance as Node2D).position = position
	target_parent.add_child(instance)
	return instance


## Увеличивает счётчик построек этого типа для пересчёта следующей цены.
func _register_build() -> void:
	_build_counts[building_name] = get_build_count() + 1


## Режим улучшения: зона остаётся на месте и копит ресурсы на следующий уровень.
func _enter_upgrade_mode() -> void:
	_is_completed = false
	_paid_wood = 0
	_paid_scrap = 0
	# Здание уже стоит внутри зоны — расширяем её, чтобы игрок мог свободно
	# заходить и оставаться в зоне апгрейда (×1.35, однократно).
	_expand_zone_for_upgrade()
	_refresh_label()
	# Подпись стала «апгрейдом» — приглушаем её, если игрок не в зоне.
	_apply_label_alpha()
	if _player_inside and _pay_timer != null:
		_pay_timer.start()


## Расширяет область срабатывания зоны для режима улучшения (×1.35).
## Форма дублируется, чтобы не менять общий ресурс Shape2D других зон.
func _expand_zone_for_upgrade() -> void:
	if _zone_expanded:
		return
	var shape_node: CollisionShape2D = _find_collision_shape()
	if shape_node == null or shape_node.shape == null:
		# Нет формы — масштабируем сам узел коллизии (если он есть).
		if shape_node != null:
			shape_node.scale *= Vector2(UPGRADE_ZONE_RADIUS_MULTIPLIER, UPGRADE_ZONE_RADIUS_MULTIPLIER)
			_zone_expanded = true
		return
	var shape: Shape2D = shape_node.shape.duplicate() as Shape2D
	if shape is RectangleShape2D:
		(shape as RectangleShape2D).size *= UPGRADE_ZONE_RADIUS_MULTIPLIER
	elif shape is CircleShape2D:
		(shape as CircleShape2D).radius *= UPGRADE_ZONE_RADIUS_MULTIPLIER
	elif shape is CapsuleShape2D:
		var capsule: CapsuleShape2D = shape as CapsuleShape2D
		capsule.radius *= UPGRADE_ZONE_RADIUS_MULTIPLIER
		capsule.height *= UPGRADE_ZONE_RADIUS_MULTIPLIER
	else:
		shape_node.scale *= Vector2(UPGRADE_ZONE_RADIUS_MULTIPLIER, UPGRADE_ZONE_RADIUS_MULTIPLIER)
		_zone_expanded = true
		return
	shape_node.shape = shape
	_zone_expanded = true


## Ищет CollisionShape2D зоны: сначала по имени, затем первый дочерний.
func _find_collision_shape() -> CollisionShape2D:
	var named: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if named != null:
		return named
	for child in get_children():
		if child is CollisionShape2D:
			return child as CollisionShape2D
	return null


## Применяет бонус за новый уровень к построенному зданию.
## Турели: +25% урона за уровень. Баррикады: +40% max HP за уровень.
## Ловушка/мастерская: +25% к их профильному параметру за уровень.
func _apply_building_upgrade() -> void:
	if _built_instance == null or not is_instance_valid(_built_instance):
		# Здание разрушено — отстраиваем заново, бонус уровня применится ниже.
		_built_instance = _spawn_building()
	if _built_instance == null or not is_instance_valid(_built_instance):
		return
	if _built_instance is Turret:
		var turret: Turret = _built_instance as Turret
		turret.damage = maxi(roundi(float(turret.damage) * (1.0 + TURRET_DAMAGE_UPGRADE)), 1)
		return
	if _built_instance is Barricade:
		var wall: Barricade = _built_instance as Barricade
		var old_max: int = wall.max_hp
		var new_max: int = maxi(roundi(float(old_max) * (1.0 + BARRICADE_HP_UPGRADE)), old_max + 1)
		wall.max_hp = new_max
		wall.current_hp = mini(wall.current_hp + (new_max - old_max), new_max)
		wall.hp_changed.emit(wall.current_hp, wall.max_hp)
		return
	if _built_instance is ElectricTrap:
		var trap: ElectricTrap = _built_instance as ElectricTrap
		trap.damage_multiplier = float(trap.damage_multiplier) * (1.0 + SUPPORT_UPGRADE)
		return
	if _built_instance is Workshop:
		var workshop: Workshop = _built_instance as Workshop
		workshop.repair_multiplier = float(workshop.repair_multiplier) * (1.0 + SUPPORT_UPGRADE)
		return


## Одноразовая зона: убираемся после постройки.
func _consume_zone() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	hide()
	queue_free()


## Многоразовая зона: сбрасываем прогресс и продолжаем оплату следующей постройки.
func _reset_progress() -> void:
	_is_completed = false
	_paid_wood = 0
	_paid_scrap = 0
	_refresh_label()
	_apply_label_alpha()
	if _player_inside and _pay_timer != null:
		_pay_timer.start()


# --- HUD-подсказка ----------------------------------------------------------

## Обновляет дочерний Label (если есть) остатком цены для игрока.
func _refresh_label() -> void:
	if _label == null:
		return
	var wood_left: int = maxi(get_wood_cost() - _paid_wood, 0)
	var scrap_left: int = maxi(get_scrap_cost() - _paid_scrap, 0)
	var title: String = _display_name(building_name)
	if _building_level > 0:
		# В режиме улучшения показываем целевой уровень (Ур. 2, Ур. 3...).
		title = "%s Ур.%d" % [_display_name(building_name), _building_level + 1]
	_label.text = _format_cost(wood_left, scrap_left, title)


func _display_name(key: String) -> String:
	match key:
		"machinegun":
			return "Пулемёт"
		"flamethrower":
			return "Огнемёт"
		"barricade":
			return "Баррикада"
		"trap":
			return "Ловушка"
		"workshop":
			return "Мастерская"
		"worker":
			return "Рабочий"
		_:
			return key

func _format_cost(wood_left: int, scrap_left: int, title: String = "") -> String:
	var parts: PackedStringArray = PackedStringArray()
	if wood_left > 0:
		parts.append("Дер. %d" % wood_left)
	if scrap_left > 0:
		parts.append("Лом %d" % scrap_left)
	if parts.is_empty():
		parts.append("Готово")
	var header: String = _display_name(title) if not title.is_empty() else _display_name(building_name)
	return "%s\n%s" % [header, "  ".join(parts)]


## Ищет узел Label: сначала по именам "Label"/"CostLabel", затем любой дочерний.
func _find_label() -> Label:
	var named: Label = get_node_or_null("Label") as Label
	if named != null:
		return named
	named = get_node_or_null("CostLabel") as Label
	if named != null:
		return named
	for child in get_children():
		if child is Label:
			return child as Label
	return null


## Ищет спрайт-рамку слота (build_pad): по имени "Sprite2D", затем первый дочерний.
func _find_pad_sprite() -> Sprite2D:
	var named: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if named != null:
		return named
	for child in get_children():
		if child is Sprite2D:
			return child as Sprite2D
	return null


# --- Скрытие слотов ночью ---------------------------------------------------

## Началась ночь: полностью скрываем рамку слота и подпись цены, чтобы не мешать обороне.
func _on_night_started(_wave: int) -> void:
	_apply_phase_visibility(true)


## Начался день: возвращаем слоту видимость и приглушаем подпись апгрейда, если игрок далеко.
func _on_day_started(_wave: int) -> void:
	_apply_phase_visibility(false)


## Ночью слот полностью скрыт (visible = false у рамки и текста цены),
## днём — виден; прозрачность подписи выставляет _apply_label_alpha().
func _apply_phase_visibility(is_night: bool) -> void:
	if _pad_sprite != null:
		_pad_sprite.visible = not is_night
	if _label != null:
		_label.visible = not is_night
	_apply_label_alpha()


## Подпись цены: 1.0, когда игрок внутри зоны или здание ещё не построено;
## 0.65 — для апгрейда уже построенного здания, пока игрок стоит в стороне.
func _apply_label_alpha() -> void:
	if _label == null:
		return
	var alpha: float = UPGRADE_LABEL_ACTIVE_ALPHA
	if is_upgrade_mode() and not _player_inside:
		alpha = UPGRADE_LABEL_IDLE_ALPHA
	_set_canvas_alpha(_label, alpha)


## Меняет только альфа-канал modulate, сохраняя оттенок спрайта/подписи.
func _set_canvas_alpha(item: CanvasItem, alpha: float) -> void:
	var color: Color = item.modulate
	color.a = alpha
	item.modulate = color


## Возвращает Timer оплаты с именем "PayTimer" (берёт существующий или создаёт).
func _setup_timer() -> Timer:
	var timer: Timer = get_node_or_null("PayTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "PayTimer"
		add_child(timer)
	timer.wait_time = PAY_INTERVAL
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_pay_tick):
		timer.timeout.connect(_on_pay_tick)
	return timer


## Сбрасывает глобальный счётчик построек (новая игра / перезапуск уровня).
static func reset_build_counts() -> void:
	_build_counts.clear()
