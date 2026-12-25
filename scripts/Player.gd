class_name Player
extends CharacterBody2D
## Игрок: top-down движение и авто-добыча ближайшего ресурса в зоне GatherArea.
##
## Физический слой: 2 (Player) — задаётся в коде.
## Маска GatherArea: слой 3 (Resources) => бит 4.
## Визуальная стопка ресурсов кладётся в узел "Visuals/BackpackAnchor".

## Слой 2 = Player => бит 2; слой 3 = Resources => бит 4.
const PLAYER_LAYER_BIT: int = 2
const RESOURCES_LAYER_BIT: int = 4
## Компактный бейдж рюкзака: иконка ресурса 9x9 + подпись количества «N/M»
## над головой персонажа (вместо высокой стопки спрайтов за спиной).
const ICON_SIZE: float = 9.0
## Верх бейджа в координатах персонажа (над головой; спрайт 32x32 => голова на y = -16).
const BADGE_Y_OFFSET: float = -35.0
const BADGE_ICON_GAP: int = 2
const BADGE_FONT_SIZE: int = 9
const BADGE_TEXT_COLOR: Color = Color(1.0, 0.97, 0.85, 1.0)
const BADGE_TEXT_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.95)
const BADGE_TEXT_OUTLINE_SIZE: int = 3
const BADGE_BG_COLOR: Color = Color(0.06, 0.07, 0.09, 0.72)
const BADGE_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
const BADGE_PADDING: int = 2
## Слой отрисовки плашки рюкзака: 0 относительно корня Player (z_as_relative = true).
## ВАЖНО: при z_index > 0 (относительном) плашка получает эффективный z выше 0 и
## рисуется ПОВЕРХ крон деревьев/построек (z = 0), даже когда персонаж за ними.
## Поэтому плашка живёт на том же слое, что и тело, и Y-сортируется вместе с ним.
const BADGE_Z_INDEX: int = 0
## Покачивание при ходьбе: скорость фазы (рад/с), амплитуда (рад), плавный возврат.
const WALK_BOB_SPEED: float = 12.0
const WALK_BOB_ANGLE: float = 0.12
const WALK_BOB_RETURN_SPEED: float = 16.0
## Плейсхолдер-цвета (если текстуры не назначены).
const WOOD_COLOR: Color = Color(0.541, 0.353, 0.169)
const SCRAP_COLOR: Color = Color(0.604, 0.639, 0.678)

## Группа игрока (по ней HUD находит Player).
const PLAYER_GROUP: String = "player"
const ENEMIES_GROUP: String = "enemies"
## Границы арены (мировые координаты): игрок не может убежать в бесконечную пустоту.
const ARENA_MIN: Vector2 = Vector2(-1100.0, -700.0)
const ARENA_MAX: Vector2 = Vector2(1100.0, 700.0)
## Кириллические клавиши ЦФЫВ (русская раскладка в браузере). В Godot 4 у enum Key
## нет констант KEY_CYRILLIC_*: keycode печатной клавиши равен Unicode-коду символа,
## поэтому задаём коды Ц/Ы/Ф/В явно (верхний и нижний регистр).
const RU_KEY_TSE_UPPER: int = 0x426
const RU_KEY_TSE_LOWER: int = 0x446
const RU_KEY_YERU_UPPER: int = 0x42B
const RU_KEY_YERU_LOWER: int = 0x44B
const RU_KEY_EF_UPPER: int = 0x424
const RU_KEY_EF_LOWER: int = 0x444
const RU_KEY_VE_UPPER: int = 0x412
const RU_KEY_VE_LOWER: int = 0x432
## Автострельба: радиус поиска цели (общий для всего оружия героя).
const AUTO_FIRE_RANGE: float = 220.0
## Оружие героя (ключи совпадают с GameManager.WEAPON_*).
## interval — пауза между выстрелами, сек; damage — урон одной пули;
## pellets — пуль за выстрел; spread — полуугол разброса, градусы;
## burst — пуль в очереди; burst_delay — пауза между пулями очереди, сек;
## sound — имя звука в SoundManager; volume_db — громкость выстрела, дБ.
const WEAPON_PISTOL: String = "pistol"
const WEAPON_SHOTGUN: String = "shotgun"
const WEAPON_RIFLE: String = "rifle"
const WEAPON_STATS: Dictionary = {
	WEAPON_PISTOL: {"interval": 0.65, "damage": 15, "pellets": 1, "spread": 2.0, "burst": 1, "burst_delay": 0.0, "sound": "shoot", "volume_db": -13.0},
	WEAPON_SHOTGUN: {"interval": 1.05, "damage": 9, "pellets": 5, "spread": 22.0, "burst": 1, "burst_delay": 0.0, "sound": "shotgun", "volume_db": -11.0},
	WEAPON_RIFLE: {"interval": 0.85, "damage": 11, "pellets": 1, "spread": 4.0, "burst": 3, "burst_delay": 0.08, "sound": "rifle", "volume_db": -14.0},
}
## Спрайты оружия в руках (маленькие пиксель-арт PNG, нарисованы смотрящими вправо).
const WEAPON_TEXTURE_PATHS: Dictionary = {
	WEAPON_PISTOL: "res://assets/sprites/weapon_pistol.png",
	WEAPON_SHOTGUN: "res://assets/sprites/weapon_shotgun.png",
	WEAPON_RIFLE: "res://assets/sprites/weapon_rifle.png",
}
## Позиция оружия в руках относительно центра игрока (уровень рук справа от тела).
const WEAPON_HAND_OFFSET: Vector2 = Vector2(10.0, 3.0)
## Рукоять каждого оружия в пикселях от левого края спрайта (спрайты смотрят вправо).
## Спрайт рисуется от offset = (−grip_x, −высота/2), поэтому вращение идёт вокруг
## точки хвата: пушка «крепится за рукоятку», а не за дуло.
const WEAPON_GRIP_X: Dictionary = {
	WEAPON_PISTOL: 4.0,
	WEAPON_SHOTGUN: 9.0,
	WEAPON_RIFLE: 8.0,
}
## Слой отрисовки оружия: 0 относительно корня Player (z_as_relative = true).
## Оружие должно Y-сортироваться вместе с телом персонажа (один слой z = 0),
## иначе при заходе за дерево/постройку пушка «просвечивает» сквозь крону.
const WEAPON_Z_INDEX: int = 0
## Скорость доворота оружия к цели (доля остатка угла в секунду) и период
## обновления цели прицеливания, сек.
const WEAPON_AIM_TURN_SPEED: float = 18.0
const WEAPON_AIM_REFRESH_INTERVAL: float = 0.15
## Граната: урон по площади, радиус, перезарядка, длительность вспышки.
const GRENADE_DAMAGE: int = 80
const GRENADE_RADIUS: float = 100.0
const GRENADE_COOLDOWN: float = 8.0
const GRENADE_FLASH_TIME: float = 0.3
const GRENADE_RING_SEGMENTS: int = 24
## Ударная волна взрыва гранаты: расширяющееся кольцо + круг, затухание за 0.25 с.
const GRENADE_SHOCKWAVE_TIME: float = 0.25
const GRENADE_SHOCKWAVE_RADIUS: float = 100.0
const GRENADE_SHOCKWAVE_SEGMENTS: int = 32
const GRENADE_SHOCKWAVE_START_SCALE: float = 0.35
const GRENADE_SHOCKWAVE_END_SCALE: float = 1.35
const GRENADE_SHOCKWAVE_FILL_COLOR: Color = Color(1.0, 0.45, 0.12, 0.45)
const GRENADE_SHOCKWAVE_RING_COLOR: Color = Color(1.0, 0.30, 0.10, 0.95)
const GRENADE_SHOCKWAVE_RING_WIDTH: float = 8.0
## Громкость взрыва гранаты, дБ (снижена на 6 дБ, чтобы не резал слух).
const EXPLOSION_SOUND_DB: float = -21.0
## Обгоревшее пятно на земле после взрыва гранаты: Polygon2D с z_index = -45,
## плавно исчезает за SCORCH_FADE_TIME (15 с) через Tween.
const SCORCH_Z_INDEX: int = -45
const SCORCH_FADE_TIME: float = 15.0
const SCORCH_RADIUS: float = 58.0
const SCORCH_CORE_RADIUS: float = 34.0
const SCORCH_SEGMENTS: int = 20
const SCORCH_OUTER_COLOR: Color = Color(0.07, 0.06, 0.05, 0.55)
const SCORCH_CORE_COLOR: Color = Color(0.03, 0.02, 0.02, 0.72)
## Здоровье и возрождение игрока.
## Точка возрождения у Костра (центр лагеря в Main.tscn — (0, 0)).
const RESPAWN_POSITION: Vector2 = Vector2(80.0, 0.0)
## Задержка возрождения после смерти, сек.
const RESPAWN_DELAY: float = 3.5
## Длительность мигающей неуязвимости сразу после возрождения, сек.
const INVULNERABILITY_TIME: float = 1.5
## Полупериод мигания (альфа) при неуязвимости, сек.
const INVULNERABILITY_BLINK_STEP: float = 0.1
## Минимальная прозрачность визуала во время мигания.
const INVULNERABILITY_BLINK_ALPHA: float = 0.35
## Активный рывок (Shift): множитель скорости, длительность и перезарядка, сек.
const DASH_SPEED_MULTIPLIER: float = 2.8
const DASH_DURATION: float = 0.18
const DASH_COOLDOWN: float = 3.0
## Громкость синтезированного звука рывка («свист ветра»), дБ.
const DASH_SOUND_DB: float = -6.0
## Звук шагов при ходьбе: интервал (сек), громкость (дБ), разброс тона (доля),
## минимальная скорость (px/с), ниже которой шаги не звучат.
const STEP_SOUND_INTERVAL: float = 0.34
const STEP_SOUND_DB: float = -16.0
const STEP_SOUND_PITCH_VARIATION: float = 0.12
const STEP_MIN_SPEED: float = 10.0
## Полупрозрачные белые следы-призраки: интервал спавна, время жизни, цвет и слой.
const DASH_GHOST_INTERVAL: float = 0.03
const DASH_GHOST_FADE_TIME: float = 0.28
const DASH_GHOST_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)
const DASH_GHOST_Z_INDEX: int = 2
## Компактная полоска HP над головой (как у зомби, создаётся программно в _ready).
const HP_BAR_WIDTH: float = 26.0
const HP_BAR_HEIGHT: float = 4.0
const HP_BAR_OFFSET_Y: float = -22.0
const HP_BAR_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const HP_BAR_FULL_COLOR: Color = Color(0.25, 0.9, 0.3, 1.0)
const HP_BAR_EMPTY_COLOR: Color = Color(0.9, 0.15, 0.15, 1.0)
## Всплывающий текст урона игрока и громкость звука автострельбы.
const DAMAGE_TEXT_COLOR: Color = Color(1.0, 0.35, 0.3)
const DAMAGE_TEXT_OFFSET_Y: float = -26.0
const AUTO_FIRE_SOUND_DB: float = -13.0
## Короткая жёлто-оранжевая вспышка света у оружия при выстреле (0.06 с, как у турели).
const MUZZLE_LIGHT_COLOR: Color = Color(1.0, 0.82, 0.45, 1.0)
const MUZZLE_LIGHT_ENERGY: float = 2.0
const MUZZLE_LIGHT_TIME: float = 0.06
const MUZZLE_LIGHT_TEXTURE_SIZE: int = 64
## Масштаб текстуры вспышки: радиус света = MUZZLE_LIGHT_TEXTURE_SIZE * scale / 2.
const MUZZLE_LIGHT_TEXTURE_SCALE: float = 0.9
## Смещение вспышки от центра игрока в сторону выстрела, px.
const MUZZLE_LIGHT_OFFSET: float = 16.0
## Точки радиального градиента вспышки [offset, alpha]: плавное затухание к краю.
const MUZZLE_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.3, 0.75],
	[0.6, 0.35],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Крит-рубка: каждый N-й успешный удар добычи даёт ×2 ресурса.
const CRIT_EVERY_HITS: int = 3
const CRIT_MULTIPLIER: int = 2
const CRIT_TEXT_COLOR: Color = Color(1.0, 0.95, 0.3)
const CRIT_TEXT_OFFSET_Y: float = -30.0
## Уведомление «Рюкзак полон!»: цвет, смещение и минимальный интервал, сек.
const FULL_TEXT_COLOR: Color = Color(1.0, 0.9, 0.25)
const FULL_TEXT_OFFSET_Y: float = -28.0
const FULL_NOTIFY_COOLDOWN: float = 2.5
## Микро-тряска камеры (Camera2D.offset): крит-рубка и взрыв гранаты.
const CRIT_SHAKE_STRENGTH: float = 3.0
const CRIT_SHAKE_TIME: float = 0.12
const GRENADE_SHAKE_STRENGTH: float = 7.0
const GRENADE_SHAKE_TIME: float = 0.3

## Компактная тень под ногами игрока (оврал, полупрозрачный, за визуалом).
const SHADOW_COLOR: Color = Color(0, 0, 0, 0.35)
const SHADOW_Z_INDEX: int = -1
const SHADOW_OVAL_WIDTH: float = 20.0
const SHADOW_OVAL_HEIGHT: float = 8.0

## «Магнит мусорщика» (карточка scavenger_magnet): множитель радиуса добычи.
const SCAVENGER_GATHER_RADIUS_MULTIPLIER: float = 2.0

## --- Карточки Пакета 3: модификаторы стрельбы героя -------------------------
## «Снайперская кучность»: разброс −45%, дальность полёта пуль +35%.
const SNIPER_SPREAD_MULTIPLIER: float = 0.55
const SNIPER_RANGE_MULTIPLIER: float = 1.35
## «Сверхзвуковые пули»: скорость +45%, урон +10%.
const SUPERSONIC_SPEED_MULTIPLIER: float = 1.45
const SUPERSONIC_DAMAGE_MULTIPLIER: float = 1.1
## «Скорострельный затвор»: интервал перезарядки всех пушек −20%.
const FAST_RELOAD_MULTIPLIER: float = 0.8
## «Бронебойные пули»: +1 пробитый зомби насквозь.
const ARMOR_PIERCING_BONUS: int = 1
## «Критический выстрел»: 20% шанс нанести ×2.5 урона.
const SHOT_CRIT_CHANCE: float = 0.2
const SHOT_CRIT_MULTIPLIER: float = 2.5
## «Вампиризм»: +2 HP за убийство зомби и цвет всплывающего «+N».
const VAMPIRISM_HEAL: int = 2
const HEAL_TEXT_COLOR: Color = Color(0.4, 1.0, 0.45)
const HEAL_TEXT_OFFSET_Y: float = -26.0
## «Кассетная граната»: 3 мини-осколка вокруг точки взрыва (урон, радиус, отступ).
const GRENADE_SHARD_COUNT: int = 3
const GRENADE_SHARD_DAMAGE: int = 30
const GRENADE_SHARD_RADIUS: float = 45.0
const GRENADE_SHARD_DISTANCE: float = 55.0
const GRENADE_SHARD_FLASH_TIME: float = 0.22
const GRENADE_SHARD_SEGMENTS: int = 14
const GRENADE_SHARD_FLASH_COLOR: Color = Color(1.0, 0.65, 0.2, 0.5)

## Разведдрон: летит по орбите вокруг игрока, когда модуль has_drone_module активен.
const DRONE_ORBIT_RADIUS: float = 34.0
const DRONE_ORBIT_SPEED: float = 2.5
const DRONE_TEXTURE_PATH: String = "res://assets/sprites/drone.png"
## Нормальный масштаб спрайта 32x32 (≈27 px — сопоставимо с персонажем).
const DRONE_BODY_SCALE: float = 0.85
## Слой отрисовки дрона: поверх персонажей и построек.
const DRONE_Z_INDEX: int = 15
## Мягкая пульсация яркости корпуса (имитация мигания голубого сенсора без ColorRect).
const DRONE_PULSE_SPEED: float = 8.0
const DRONE_PULSE_MIN_BRIGHTNESS: float = 0.88
const DRONE_PULSE_MAX_BRIGHTNESS: float = 1.0
## Контактная тень под дроном: абсолютный z = -1 (под персонажем, а не над ним).
const DRONE_SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.30)
const DRONE_SHADOW_Z_INDEX: int = -1
const DRONE_SHADOW_OVAL_WIDTH: float = 18.0
const DRONE_SHADOW_OVAL_HEIGHT: float = 7.0
const DRONE_SHADOW_OFFSET_Y: float = 9.0

@export var move_speed: float = 160.0
## Интервал авто-добычи, сек (синхронизирован с GatherTimer).
@export var gather_interval: float = 0.6
@export var mine_power: int = 1
@export var max_capacity: int = 10
## Здоровье игрока (максимум / текущее).
@export var max_hp: int = 100
## Снаряд для автострельбы (Bullet.tscn).
@export var bullet_scene: PackedScene = null

## Необязательные иконки; если не заданы — рисуется цветной квадрат-плейсхолдер.
@export var wood_icon: Texture2D = null
@export var scrap_icon: Texture2D = null

## Стек собранных ресурсов (строковые типы: "wood" / "scrap").
var backpack: Array[String] = []
## Текущее здоровье игрока.
var current_hp: int = 100
## Игрок мёртв (до возрождения у Костра).
var is_dead: bool = false

## Сигнал об изменении HP игрока (для HUD / внешних систем).
signal player_hp_changed(current_hp: int, max_hp: int)
## Игрок умер (_die()): HUD показывает крупный отсчёт до возрождения.
signal player_died
## Игрок возродился (_respawn()): HUD скрывает отсчёт возрождения.
signal player_respawned

var _gather_timer: Timer = null
var _auto_fire_timer: Timer = null
var _respawn_timer: Timer = null
## Последнее ненулевое направление движения (бросок гранаты без цели).
var _last_move_dir: Vector2 = Vector2.RIGHT
## Оставшееся время перезарядки гранаты, сек (0.0 — готова).
var _grenade_cooldown_left: float = 0.0
## Оставшееся время неуязвимости после возрождения, сек (0.0 — уязвим).
var _invulnerable_left: float = 0.0
var _invuln_tween: Tween = null
## Рывок: остаток активного времени и перезарядки, направление и таймер следов.
var _dash_time_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_ghost_timer: float = 0.0
var _hp_bar: Node2D = null
var _hp_bar_fill: ColorRect = null
## Фаза покачивания при ходьбе.
var _walk_time: float = 0.0
## Остаток до следующего звука шага, сек (STEP_SOUND_INTERVAL).
var _step_sound_timer: float = 0.0
## Тень под ногами (Polygon2D овал).
var _shadow: Polygon2D = null
## Разведдрон: узел-тело, пиксельный спрайт корпуса и контактная тень под ним.
var _drone: Node2D = null
var _drone_body: Sprite2D = null
var _drone_shadow: Polygon2D = null
## Текущий угол на орбите и фаза пульсации корпуса.
var _drone_orbit_angle: float = 0.0
var _drone_blink_time: float = 0.0
## Базовая X-координата якоря рюкзака (для зеркального переноса стопки за спину).
var _backpack_origin_x: float = 0.0
## Компактный бейдж рюкзака (создаётся лениво в _update_backpack_visuals).
var _backpack_badge: PanelContainer = null
var _backpack_badge_row: HBoxContainer = null
var _backpack_badge_label: Label = null
## Иконки в бейдже: одна (wood/scrap) или две (wood + scrap при смешанном грузе).
var _backpack_badge_icons: Array[Control] = []
## Текущий набор иконок: "wood", "scrap" или "mixed".
var _backpack_badge_icon_key: String = ""
## Форма GatherArea (для ×2 радиуса добычи карточкой scavenger_magnet).
var _gather_shape: CollisionShape2D = null
var _gather_base_radius: float = 0.0
var _gather_radius_boosted: bool = false
## Счётчик успешных ударов добычи (каждый 3-й — критический).
var _gather_hit_counter: int = 0
## Остаток паузы перед повторным «Рюкзак полон!», сек.
var _full_notify_cooldown_left: float = 0.0
## Тряска камеры: оставшееся время, полная длительность и амплитуда, px.
var _shake_time_left: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0
var _camera: Camera2D = null
## Вспышка света у оружия при выстреле (создаётся программно в _ready).
var _muzzle_light: PointLight2D = null
var _muzzle_light_tween: Tween = null
## Оружие в руках: спрайт, поворачивается к ближайшему зомби (создаётся в _ready).
var _weapon_sprite: Sprite2D = null
## Текущая цель прицеливания и остаток до следующего поиска цели, сек.
var _aim_target: Node2D = null
var _aim_refresh_left: float = 0.0
## Очередь автомата: сколько пуль осталось, пауза до следующей и параметры залпа.
var _burst_shots_left: int = 0
var _burst_delay_left: float = 0.0
var _burst_stats: Dictionary = {}
var _burst_weapon_id: String = ""
var _burst_dir: Vector2 = Vector2.RIGHT
## Базовое (без прокачки за забег) максимальное HP игрока.
var _base_max_hp: int = 0

@onready var _gather_area: Area2D = get_node_or_null("GatherArea") as Area2D
@onready var _backpack_anchor: Node2D = get_node_or_null("Visuals/BackpackAnchor") as Node2D
@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
@onready var _visuals: Node2D = get_node_or_null("Visuals") as Node2D


func _ready() -> void:
	collision_layer = PLAYER_LAYER_BIT
	if _gather_area != null:
		# Обнаруживаем только узлы ресурсов (слой 3).
		_gather_area.collision_mask = RESOURCES_LAYER_BIT
	_setup_gather_radius()
	add_to_group(PLAYER_GROUP)
	_camera = get_node_or_null("Camera2D") as Camera2D
	# Базовое HP запоминаем до прокачки героя (+25 за уровень «Здоровье героя»).
	_base_max_hp = max_hp
	current_hp = max_hp
	is_dead = false
	_gather_timer = _setup_gather_timer()
	_auto_fire_timer = _setup_auto_fire_timer()
	_respawn_timer = _setup_respawn_timer()
	_build_hp_bar()
	_build_shadow()
	if _backpack_anchor != null:
		_backpack_origin_x = _backpack_anchor.position.x
	_apply_backpack_facing()
	_setup_drone_visual()
	_build_muzzle_light()
	_setup_weapon_visual()
	# Прокачка героя и смена оружия из HUD применяются на лету.
	if not GameManager.weapon_changed.is_connected(_on_weapon_changed):
		GameManager.weapon_changed.connect(_on_weapon_changed)
	if not GameManager.hero_upgrades_changed.is_connected(_on_hero_upgrades_changed):
		GameManager.hero_upgrades_changed.connect(_on_hero_upgrades_changed)
	_apply_hero_upgrades()
	# Первый player_hp_changed шлём отложенно, чтобы HUD успел подключиться.
	_announce_hp.call_deferred()


func _physics_process(delta: float) -> void:
	# Тряска камеры и кулдаун уведомления обновляются даже без движения.
	_update_camera_shake(delta)
	if _full_notify_cooldown_left > 0.0:
		_full_notify_cooldown_left = maxf(_full_notify_cooldown_left - delta, 0.0)
	if is_dead:
		return
	# Пересчёт радиуса добычи по карточке «Магнит мусорщика» (меняется один раз).
	_apply_gather_radius()
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
		if _invulnerable_left <= 0.0:
			_end_invulnerability()
	if _dash_cooldown_left > 0.0:
		_dash_cooldown_left = maxf(_dash_cooldown_left - delta, 0.0)
	if _grenade_cooldown_left > 0.0:
		_grenade_cooldown_left = maxf(_grenade_cooldown_left - delta, 0.0)
	var input_dir: Vector2 = _read_move_input()
	if input_dir.length_squared() > 0.0001:
		_last_move_dir = input_dir.normalized()
	# Флаг «кадр рывка» фиксируем до уменьшения таймера: на последнем кадре рывка
	# шаги ещё не звучат, даже если _dash_time_left стал нулём.
	var is_dashing: bool = _dash_time_left > 0.0
	if is_dashing:
		# Активный рывок: движение по зафиксированному направлению с ×2.8 скорости
		# и шлейфом полупрозрачных белых призраков.
		_dash_time_left = maxf(_dash_time_left - delta, 0.0)
		velocity = _dash_dir * get_move_speed() * DASH_SPEED_MULTIPLIER
		_update_dash_ghosts(delta)
		_update_walk_animation(delta, _dash_dir)
	else:
		velocity = input_dir * get_move_speed()
		_update_walk_animation(delta, input_dir)
	move_and_slide()
	# Границы арены: не даём игроку уйти за пределы карты в пустоту.
	global_position.x = clampf(global_position.x, ARENA_MIN.x, ARENA_MAX.x)
	global_position.y = clampf(global_position.y, ARENA_MIN.y, ARENA_MAX.y)
	_update_drone_visual(delta)
	_update_weapon_aim(delta)
	_update_burst(delta)
	_update_step_sound(delta, is_dashing)


## Покачивание при ходьбе (sin * 0.12), плавный возврат на месте и разворот по X.
func _update_walk_animation(delta: float, input_dir: Vector2) -> void:
	if _sprite == null:
		return
	if input_dir.length_squared() > 0.0001:
		_walk_time += delta * WALK_BOB_SPEED
		_sprite.rotation = sin(_walk_time) * WALK_BOB_ANGLE
		if absf(input_dir.x) > 0.01:
			_sprite.flip_h = input_dir.x < 0.0
	else:
		_walk_time = 0.0
		_sprite.rotation = lerpf(_sprite.rotation, 0.0, clampf(WALK_BOB_RETURN_SPEED * delta, 0.0, 1.0))
		if absf(_sprite.rotation) < 0.001:
			_sprite.rotation = 0.0
	# Стопка ресурсов всегда остаётся за спиной: при развороте влево зеркалим X якоря.
	_apply_backpack_facing()


## Звук шагов при ходьбе: каждые STEP_SOUND_INTERVAL (0.34 с), пока игрок жив,
## реально двигается (velocity.length() > STEP_MIN_SPEED) и не в рывке.
## В рывке и на месте таймер сбрасывается, чтобы шаг не «догонял» после остановки.
func _update_step_sound(delta: float, is_dashing: bool) -> void:
	if is_dead or is_dashing or velocity.length() <= STEP_MIN_SPEED:
		_step_sound_timer = 0.0
		return
	_step_sound_timer -= delta
	if _step_sound_timer <= 0.0:
		_step_sound_timer = STEP_SOUND_INTERVAL
		SoundManager.play("step", STEP_SOUND_DB, STEP_SOUND_PITCH_VARIATION)


## Зеркалит позицию стопки ресурсов при развороте спрайта по горизонтали:
## смотрит вправо (flip_h = false) — стопка слева (position.x = -abs(base_x)),
## смотрит влево (flip_h = true) — стопка справа, за спиной (position.x = +abs(base_x)),
## чтобы брёвна и лом всегда лежали на рюкзаке, а не на лице персонажа.
func _apply_backpack_facing() -> void:
	if _backpack_anchor == null:
		return
	var facing_left: bool = _sprite != null and _sprite.flip_h
	var base_x: float = absf(_backpack_origin_x)
	_backpack_anchor.position.x = base_x if facing_left else -base_x
	# После зеркального сдвига якоря переставляем бейдж, чтобы он остался по центру.
	_layout_backpack_badge()


## Создаёт компактную тёмную полупрозрачную тень под ногами игрока (оврал, z_index = -1),
## чтобы персонаж чётко «стоял» на земле.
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


## Программно создаёт визуал Разведдрона: пиксельный спрайт корпуса 32x32 и контактную тень.
## Дрон виден только когда модуль has_drone_module активен (карта или ящик).
func _setup_drone_visual() -> void:
	if _drone != null:
		return
	var has_module: bool = bool(GameManager.get_modifier("has_drone_module", false))

	_drone = Node2D.new()
	_drone.name = "Drone"
	_drone.z_index = DRONE_Z_INDEX
	_drone.visible = has_module and not is_dead

	# Контактная тень под дроном: z_as_relative = false, чтобы тень (z = -1)
	# рисовалась под персонажем и не «всплывала» вместе с корпусом (z = 15).
	_drone_shadow = Polygon2D.new()
	_drone_shadow.name = "Shadow"
	_drone_shadow.z_as_relative = false
	_drone_shadow.z_index = DRONE_SHADOW_Z_INDEX
	_drone_shadow.color = DRONE_SHADOW_COLOR
	_drone_shadow.polygon = _make_shadow_oval(DRONE_SHADOW_OVAL_WIDTH, DRONE_SHADOW_OVAL_HEIGHT)
	_drone_shadow.position = Vector2(0.0, DRONE_SHADOW_OFFSET_Y)
	_drone.add_child(_drone_shadow)

	# Пиксельный корпус дрона (32x32, top-down 2.5d) с 4 роторами и голубым сенсором.
	_drone_body = Sprite2D.new()
	_drone_body.name = "Body"
	var tex: Texture2D = load(DRONE_TEXTURE_PATH) as Texture2D
	if tex != null:
		_drone_body.texture = tex
		_drone_body.scale = Vector2.ONE * DRONE_BODY_SCALE
	_drone_body.position = Vector2.ZERO
	_drone.add_child(_drone_body)

	add_child(_drone)


## Обновляет орбиту и пульсацию Разведдрона каждый кадр (чисто визуально).
func _update_drone_visual(delta: float) -> void:
	var has_module: bool = bool(GameManager.get_modifier("has_drone_module", false))
	if _drone == null and has_module:
		_setup_drone_visual()
	if _drone == null:
		return

	# Показываем дрон только при активном модуле и живом игроке.
	var should_show: bool = has_module and not is_dead
	if _drone.visible != should_show:
		_drone.visible = should_show

	if should_show:
		# Орбита вокруг игрока (радиус 34 px, равномерное движение).
		_drone_orbit_angle += delta * DRONE_ORBIT_SPEED
		var offset: Vector2 = Vector2(1.0, 0.0).rotated(_drone_orbit_angle) * DRONE_ORBIT_RADIUS
		_drone.position = offset

		# Мягкая пульсация яркости корпуса (имитация мигания сенсора, без ColorRect).
		_drone_blink_time += delta
		if _drone_body != null:
			var blink: float = 0.5 + 0.5 * sin(_drone_blink_time * DRONE_PULSE_SPEED)
			var brightness: float = lerpf(DRONE_PULSE_MIN_BRIGHTNESS, DRONE_PULSE_MAX_BRIGHTNESS, blink)
			_drone_body.modulate = Color(brightness, brightness, brightness, 1.0)


## Итоговая скорость с учётом апгрейдов (GameManager: player_speed_mult).
func get_move_speed() -> float:
	return move_speed * float(GameManager.get_modifier("player_speed_mult", 1.0))


## Текущее направление движения с клавиатуры/джойстика (WASD/ЦФЫВ, стрелки, ui_*).
func _read_move_input() -> Vector2:
	var input_dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	# Стрелки и WASD/ЦФЫВ напрямую: в input map привязаны только латинские WASD,
	# а в браузере при русской раскладке приходят кириллические KEY_CYRILLIC_*.
	var key_dir: Vector2 = Vector2(
		float(_is_move_right_pressed()) - float(_is_move_left_pressed()),
		float(_is_move_down_pressed()) - float(_is_move_up_pressed()))
	input_dir += key_dir
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	return input_dir


## Влево: стрелка, A (латиница) или Ф (русская раскладка ЦФЫВ).
## physical_keycode (KEY_A) одинаков для любой раскладки — страхует Web-сборку.
func _is_move_left_pressed() -> bool:
	return (Input.is_key_pressed(KEY_LEFT)
		or Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_A)
		or Input.is_key_pressed(RU_KEY_EF_UPPER as Key) or Input.is_key_pressed(RU_KEY_EF_LOWER as Key))


## Вправо: стрелка, D (латиница) или В (русская раскладка ЦФЫВ).
func _is_move_right_pressed() -> bool:
	return (Input.is_key_pressed(KEY_RIGHT)
		or Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_D)
		or Input.is_key_pressed(RU_KEY_VE_UPPER as Key) or Input.is_key_pressed(RU_KEY_VE_LOWER as Key))


## Вверх: стрелка, W (латиница) или Ц (русская раскладка ЦФЫВ).
func _is_move_up_pressed() -> bool:
	return (Input.is_key_pressed(KEY_UP)
		or Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_W)
		or Input.is_key_pressed(RU_KEY_TSE_UPPER as Key) or Input.is_key_pressed(RU_KEY_TSE_LOWER as Key))


## Вниз: стрелка, S (латиница) или Ы (русская раскладка ЦФЫВ).
func _is_move_down_pressed() -> bool:
	return (Input.is_key_pressed(KEY_DOWN)
		or Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_S)
		or Input.is_key_pressed(RU_KEY_YERU_UPPER as Key) or Input.is_key_pressed(RU_KEY_YERU_LOWER as Key))


## Активный рывок (Shift): ×2.8 скорости на DASH_DURATION (0.18 с), неуязвимость
## к урону и белые следы-призраки; перезарядка DASH_COOLDOWN (3.0 с).
## Возвращает true, если рывок начался.
func try_dash() -> bool:
	if is_dead or _dash_time_left > 0.0 or _dash_cooldown_left > 0.0:
		return false
	var input_dir: Vector2 = _read_move_input()
	if input_dir.length_squared() > 0.0001:
		_dash_dir = input_dir.normalized()
	elif _last_move_dir.length_squared() > 0.0001:
		_dash_dir = _last_move_dir.normalized()
	else:
		_dash_dir = Vector2.RIGHT
	_dash_time_left = DASH_DURATION
	_dash_cooldown_left = get_dash_cooldown_total()
	_dash_ghost_timer = 0.0
	_spawn_dash_ghost()
	SoundManager.play("dash", DASH_SOUND_DB, 0.05)
	return true


## Спавнит призрак каждые DASH_GHOST_INTERVAL секунд, пока идёт рывок.
func _update_dash_ghosts(delta: float) -> void:
	_dash_ghost_timer -= delta
	if _dash_ghost_timer <= 0.0:
		_dash_ghost_timer = DASH_GHOST_INTERVAL
		_spawn_dash_ghost()


## Полупрозрачный белый след-призрак: копия спрайта игрока в текущей позиции,
## плавно гаснет через Tween и удаляется (без шейдеров, безопасно для веба).
func _spawn_dash_ghost() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	var parent: Node = get_parent()
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.name = "DashGhost"
	ghost.texture = _sprite.texture
	ghost.flip_h = _sprite.flip_h
	ghost.rotation = _sprite.rotation
	ghost.scale = _sprite.scale
	ghost.z_index = DASH_GHOST_Z_INDEX
	ghost.z_as_relative = false
	ghost.modulate = DASH_GHOST_COLOR
	parent.add_child(ghost)
	ghost.global_position = global_position
	var tween: Tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, DASH_GHOST_FADE_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ghost.queue_free)


## Запоминает базовый радиус GatherArea (CircleShape2D из Player.tscn).
func _setup_gather_radius() -> void:
	if _gather_area == null:
		return
	var shape_node: CollisionShape2D = _gather_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is CircleShape2D):
		return
	_gather_shape = shape_node
	_gather_base_radius = (shape_node.shape as CircleShape2D).radius


## «Магнит мусорщика»: ×2 радиуса добычи (новая CircleShape2D, чтобы не менять
## общий ресурс формы из сцены). Применяется один раз при смене состояния флага.
func _apply_gather_radius() -> void:
	if _gather_shape == null or _gather_base_radius <= 0.0:
		return
	var boosted: bool = bool(GameManager.get_modifier("scavenger_magnet", false))
	if boosted == _gather_radius_boosted:
		return
	_gather_radius_boosted = boosted
	var radius: float = _gather_base_radius * (SCAVENGER_GATHER_RADIUS_MULTIPLIER if boosted else 1.0)
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	_gather_shape.shape = circle


## Пробел (ui_accept) или правая кнопка мыши — бросок гранаты, если модуль выдан.
## Shift — активный рывок (неуязвимость + ускорение, перезарядка 3 сек).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_SHIFT:
			if try_dash():
				get_viewport().set_input_as_handled()
			return
	var wants_grenade: bool = event.is_action_pressed("ui_accept") and not event.is_echo()
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT and mouse_button.pressed:
			wants_grenade = true
	if wants_grenade:
		if throw_grenade():
			get_viewport().set_input_as_handled()


## Забирает одну единицу ресурса указанного типа из рюкзака (вызывает StorageZone).
func take_resource(res_type: String) -> bool:
	var index: int = backpack.find(res_type)
	if index == -1:
		return false
	backpack.remove_at(index)
	_update_backpack_visuals()
	return true


## Текущая вместимость рюкзака с учётом мета-улучшения «Рюкзак героя»
## (GameManager: hero_capacity_bonus = +3 за уровень) и прокачки героя за забег
## (GameManager: hero_extra_capacity = +3 за уровень).
func get_max_capacity() -> int:
	return max_capacity + int(GameManager.get_modifier("hero_capacity_bonus", 0)) + int(GameManager.get_modifier("hero_extra_capacity", 0))


func is_full() -> bool:
	return backpack.size() >= get_max_capacity()


## Множитель перезарядки навыков: мета-улучшение «Перезарядка навыков» (−8% за уровень)
## и прокачка героя за забег «Перезарядка навыков» (−10% за уровень, до −50%).
func get_cooldown_multiplier() -> float:
	var meta_mult: float = float(GameManager.get_modifier("ability_cooldown_mult", 1.0))
	var hero_mult: float = float(GameManager.get_modifier("hero_cooldown_mult", 1.0))
	return clampf(meta_mult * hero_mult, 0.05, 1.0)


## Полная перезарядка гранаты с учётом мета-улучшения (для HUD и логики).
func get_grenade_cooldown_total() -> float:
	return GRENADE_COOLDOWN * get_cooldown_multiplier()


## Полная перезарядка рывка с учётом мета-улучшения (для HUD и логики).
func get_dash_cooldown_total() -> float:
	return DASH_COOLDOWN * get_cooldown_multiplier()


# --- Здоровье / смерть / возрождение ----------------------------------------

## Применяет урон игроку. Игнорируется, если игрок мёртв, неуязвим
## (мигание после возрождения или активный рывок) или урон <= 0.
func take_damage(amount: int) -> void:
	if is_dead or amount <= 0 or _invulnerable_left > 0.0 or _dash_time_left > 0.0:
		return
	current_hp = maxi(current_hp - amount, 0)
	_refresh_hp_bar()
	# Всплывающий «-N» над игроком при получении урона.
	FloatingText.spawn(get_parent(), global_position + Vector2(0.0, DAMAGE_TEXT_OFFSET_Y), "-%d" % amount, DAMAGE_TEXT_COLOR)
	if current_hp <= 0:
		_die()
		return
	player_hp_changed.emit(current_hp, max_hp)


## Лечит игрока (карточка «Вампиризм»): +amount HP, не выше max_hp.
## Показывает зелёное «+N» и обновляет полоску HP/сигнал для HUD.
func heal(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	var before: int = current_hp
	current_hp = mini(current_hp + amount, max_hp)
	var healed: int = current_hp - before
	if healed <= 0:
		return
	_refresh_hp_bar()
	player_hp_changed.emit(current_hp, max_hp)
	FloatingText.spawn(get_parent(), global_position + Vector2(0.0, HEAL_TEXT_OFFSET_Y), "+%d" % healed, HEAL_TEXT_COLOR)


## Жив ли игрок (удобно для зомби-охранников и внешних систем).
func is_alive() -> bool:
	return not is_dead


## Сколько секунд осталось до возрождения (0.0 — игрок жив). Для HUD:
## читает остаток RespawnTimer.time_left каждый кадр.
func get_respawn_time_left() -> float:
	if not is_dead or _respawn_timer == null:
		return 0.0
	return maxf(_respawn_timer.time_left, 0.0)


## Смерть: скрываем визуал, отключаем движение/стрельбу/добычу, теряем рюкзак
## и запускаем таймер возрождения у Костра.
func _die() -> void:
	if is_dead:
		return
	is_dead = true
	current_hp = 0
	velocity = Vector2.ZERO
	_dash_time_left = 0.0
	# Незаконченная очередь автомата не «догоняет» после возрождения.
	_burst_shots_left = 0
	_burst_delay_left = 0.0
	# Сбрасываем неразгруженный рюкзак.
	backpack.clear()
	_update_backpack_visuals()
	_set_player_visible(false)
	collision_layer = 0
	if _gather_area != null:
		_gather_area.set_deferred("monitoring", false)
	if _gather_timer != null:
		_gather_timer.stop()
	if _auto_fire_timer != null:
		_auto_fire_timer.stop()
	_end_invulnerability()
	_refresh_hp_bar()
	player_hp_changed.emit(current_hp, max_hp)
	if _respawn_timer != null:
		_respawn_timer.start()
	player_died.emit()


## Возрождение у Костра с полным HP и короткой мигающей неуязвимостью.
func _respawn() -> void:
	is_dead = false
	global_position = RESPAWN_POSITION
	velocity = Vector2.ZERO
	current_hp = max_hp
	_dash_time_left = 0.0
	_dash_cooldown_left = 0.0
	collision_layer = PLAYER_LAYER_BIT
	if _gather_area != null:
		_gather_area.set_deferred("monitoring", true)
	_set_player_visible(true)
	_refresh_hp_bar()
	if _gather_timer != null:
		_gather_timer.start()
	if _auto_fire_timer != null:
		_auto_fire_timer.start()
	_start_invulnerability(INVULNERABILITY_TIME)
	player_hp_changed.emit(current_hp, max_hp)
	player_respawned.emit()


func _setup_gather_timer() -> Timer:
	var timer: Timer = get_node_or_null("GatherTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "GatherTimer"
		add_child(timer)
	timer.wait_time = gather_interval
	timer.one_shot = false
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_gather_tick):
		timer.timeout.connect(_on_gather_tick)
	return timer


func _on_gather_tick() -> void:
	if is_dead:
		return
	if is_full():
		# Рюкзак уже полон — напоминаем (не чаще раза в FULL_NOTIFY_COOLDOWN).
		_notify_backpack_full()
		return
	var node: ResourceNode = _find_nearest_mineable()
	if node == null:
		return
	var extracted: int = node.mine(mine_power)
	if extracted <= 0:
		return
	# Бонус добычи из апгрейдов (GameManager: gather_yield_bonus).
	extracted += int(GameManager.get_modifier("gather_yield_bonus", 0))
	# Крит-рубка: каждый 3-й удар даёт ×2 ресурса, яркий текст и тряску камеры.
	_gather_hit_counter += 1
	if _gather_hit_counter % CRIT_EVERY_HITS == 0:
		extracted *= CRIT_MULTIPLIER
		FloatingText.spawn(get_parent(), node.global_position + Vector2(0.0, CRIT_TEXT_OFFSET_Y), "КРИТ! +%d" % extracted, CRIT_TEXT_COLOR)
		_add_camera_shake(CRIT_SHAKE_STRENGTH, CRIT_SHAKE_TIME)
	for _i in extracted:
		if is_full():
			break
		backpack.append(node.get_resource_type())
	_update_backpack_visuals()
	if is_full():
		_notify_backpack_full()


## Жёлтое всплывающее «Рюкзак полон!» над игроком, не чаще раза в 2.5 сек.
func _notify_backpack_full() -> void:
	if _full_notify_cooldown_left > 0.0:
		return
	_full_notify_cooldown_left = FULL_NOTIFY_COOLDOWN
	FloatingText.spawn(get_parent(), global_position + Vector2(0.0, FULL_TEXT_OFFSET_Y), "Рюкзак полон!", FULL_TEXT_COLOR)


## Запускает микро-тряску камеры (Camera2D.offset) заданной силы и длительности.
func _add_camera_shake(strength: float, duration: float) -> void:
	if _camera == null or strength <= 0.0 or duration <= 0.0:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time_left = maxf(_shake_time_left, duration)


## Каждый физический кадр затухающе смещает Camera2D.offset случайным вектором;
## по окончании тряски возвращает смещение к нулю.
func _update_camera_shake(delta: float) -> void:
	if _camera == null or _shake_time_left <= 0.0:
		return
	_shake_time_left = maxf(_shake_time_left - delta, 0.0)
	if _shake_time_left <= 0.0:
		_camera.offset = Vector2.ZERO
		_shake_duration = 0.0
		_shake_strength = 0.0
		return
	var ratio: float = _shake_time_left / maxf(_shake_duration, 0.001)
	var amp: float = _shake_strength * ratio
	_camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))


## Находит ближайший добываемый узел среди тел внутри GatherArea.
## Мигающая неуязвимость: зацикленный Tween гасит/восстанавливает прозрачность;
## по истечении времени _end_invulnerability() его останавливает.
func _start_invulnerability(duration: float) -> void:
	_invulnerable_left = duration
	if _invuln_tween != null and _invuln_tween.is_valid():
		_invuln_tween.kill()
	modulate.a = 1.0
	_invuln_tween = create_tween()
	_invuln_tween.set_loops()
	_invuln_tween.tween_property(self, "modulate:a", INVULNERABILITY_BLINK_ALPHA, INVULNERABILITY_BLINK_STEP)
	_invuln_tween.tween_property(self, "modulate:a", 1.0, INVULNERABILITY_BLINK_STEP)


func _end_invulnerability() -> void:
	_invulnerable_left = 0.0
	if _invuln_tween != null and _invuln_tween.is_valid():
		_invuln_tween.kill()
	_invuln_tween = null
	modulate.a = 1.0


## Скрывает/показывает визуал игрока (спрайт, рюкзак, оружие, полоску HP) при смерти.
func _set_player_visible(show_player: bool) -> void:
	if _sprite != null:
		_sprite.visible = show_player
	if _visuals != null:
		_visuals.visible = show_player
	if _weapon_sprite != null:
		_weapon_sprite.visible = show_player
	if _hp_bar != null:
		_hp_bar.visible = show_player


## Возвращает Timer возрождения (берёт существующий или создаёт).
func _setup_respawn_timer() -> Timer:
	var timer: Timer = get_node_or_null("RespawnTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "RespawnTimer"
		add_child(timer)
	timer.wait_time = RESPAWN_DELAY
	timer.one_shot = true
	timer.autostart = false
	if not timer.timeout.is_connected(_respawn):
		timer.timeout.connect(_respawn)
	return timer


## Создаёт компактную полоску HP над головой (как у зомби): фон + цветная заливка.
func _build_hp_bar() -> void:
	if _hp_bar != null:
		return
	_hp_bar = Node2D.new()
	_hp_bar.name = "HpBar"
	_hp_bar.position = Vector2(0.0, HP_BAR_OFFSET_Y)
	# Полоска HP — часть персонажа: тот же слой (0 относительно), что и тело,
	# чтобы Y-сортировка скрывала её за кроной дерева вместе с игроком.
	_hp_bar.z_as_relative = true
	_hp_bar.z_index = 0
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
## Полоска скрыта, пока игрок жив и полностью здоров (100% HP).
func _refresh_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = 0.0
	if max_hp > 0:
		ratio = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH * ratio, HP_BAR_HEIGHT)
	_hp_bar_fill.color = HP_BAR_EMPTY_COLOR.lerp(HP_BAR_FULL_COLOR, ratio)
	if _hp_bar != null and not is_dead:
		_hp_bar.visible = current_hp < max_hp


func _announce_hp() -> void:
	player_hp_changed.emit(current_hp, max_hp)


func _find_nearest_mineable() -> ResourceNode:
	if _gather_area == null:
		return null
	var best: ResourceNode = null
	var best_dist: float = INF
	for body in _gather_area.get_overlapping_bodies():
		if body is ResourceNode:
			var res := body as ResourceNode
			if not res.is_mineable():
				continue
			var d: float = global_position.distance_squared_to(res.global_position)
			if d < best_dist:
				best_dist = d
				best = res
	return best


## Есть ли у игрока модуль гранаты (выдаётся из ящиков / карточек).
func has_grenade_module() -> bool:
	return bool(GameManager.get_modifier("has_grenade_module", false))


## Сколько секунд осталось до готовности гранаты (0.0 — готова). Для HUD.
func get_grenade_cooldown_left() -> float:
	return _grenade_cooldown_left


## Сколько секунд осталось до готовности рывка (0.0 — рывок готов). Для HUD-кнопки.
func get_dash_cooldown_left() -> float:
	return _dash_cooldown_left


## Бросок гранаты: GRENADE_DAMAGE всем зомби в радиусе GRENADE_RADIUS вокруг точки броска.
## Точка — ближайший враг в радиусе AUTO_FIRE_RANGE, иначе — перед игроком по направлению движения.
## Возвращает true, если бросок состоялся (модуль есть и перезарядка прошла).
func throw_grenade() -> bool:
	if is_dead or not has_grenade_module() or _grenade_cooldown_left > 0.0:
		return false
	_grenade_cooldown_left = get_grenade_cooldown_total()
	var center: Vector2 = _get_grenade_target()
	var radius_sq: float = GRENADE_RADIUS * GRENADE_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		if enemy.global_position.distance_squared_to(center) <= radius_sq and enemy.has_method("take_damage"):
			enemy.take_damage(GRENADE_DAMAGE)
	# «Кассетная граната»: 3 мини-осколка разлетаются вокруг точки взрыва.
	if bool(GameManager.get_modifier("cassette_grenade", false)):
		_spawn_grenade_shards(center)
	_play_grenade_flash(center)
	_play_explosion_shockwave(center)
	_spawn_grenade_scorch(center)
	SoundManager.play("explosion", EXPLOSION_SOUND_DB, 0.05)
	# Тряска камеры для ощущения мощности взрыва.
	_add_camera_shake(GRENADE_SHAKE_STRENGTH, GRENADE_SHAKE_TIME)
	return true


## «Кассетная граната»: GRENADE_SHARD_COUNT мини-осколков равномерно по кругу
## вокруг точки взрыва; каждый бьёт зомби в своём маленьком радиусе и вспыхивает.
func _spawn_grenade_shards(center: Vector2) -> void:
	for i in GRENADE_SHARD_COUNT:
		var angle: float = TAU * float(i) / float(GRENADE_SHARD_COUNT)
		var shard_center: Vector2 = center + Vector2.RIGHT.rotated(angle) * GRENADE_SHARD_DISTANCE
		_damage_enemies_in_radius(shard_center, GRENADE_SHARD_RADIUS, GRENADE_SHARD_DAMAGE)
		_play_grenade_shard_flash(shard_center)


## Наносит урон всем живым зомби в радиусе radius вокруг точки center.
func _damage_enemies_in_radius(center: Vector2, radius: float, amount: int) -> void:
	if amount <= 0 or radius <= 0.0:
		return
	var radius_sq: float = radius * radius
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		if enemy.global_position.distance_squared_to(center) <= radius_sq and enemy.has_method("take_damage"):
			enemy.take_damage(amount)


## Маленькая оранжевая вспышка мини-осколка (Polygon2D, гаснет через Tween).
func _play_grenade_shard_flash(center: Vector2) -> void:
	if get_parent() == null:
		return
	var flash: Polygon2D = Polygon2D.new()
	flash.name = "GrenadeShardFlash"
	var points: PackedVector2Array = PackedVector2Array()
	for i in GRENADE_SHARD_SEGMENTS:
		var angle: float = TAU * float(i) / float(GRENADE_SHARD_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * GRENADE_SHARD_RADIUS)
	flash.polygon = points
	flash.color = GRENADE_SHARD_FLASH_COLOR
	get_parent().add_child(flash)
	flash.global_position = center
	var tween: Tween = flash.create_tween()
	tween.tween_property(flash, "modulate:a", 0.0, GRENADE_SHARD_FLASH_TIME)
	tween.tween_callback(flash.queue_free)


func _get_grenade_target() -> Vector2:
	var enemy: Node2D = _find_nearest_enemy(AUTO_FIRE_RANGE)
	if enemy != null:
		return enemy.global_position
	return global_position + _last_move_dir * GRENADE_RADIUS


## Кольцо взрыва: Polygon2D, который плавно гаснет через Tween (без шейдеров).
func _play_grenade_flash(center: Vector2) -> void:
	if get_parent() == null:
		return
	var ring: Polygon2D = Polygon2D.new()
	var points: PackedVector2Array = PackedVector2Array()
	for i in GRENADE_RING_SEGMENTS:
		var angle: float = TAU * float(i) / float(GRENADE_RING_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * GRENADE_RADIUS)
	ring.polygon = points
	ring.color = Color(1.0, 0.6, 0.2, 0.45)
	get_parent().add_child(ring)
	ring.global_position = center
	var tween: Tween = ring.create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, GRENADE_FLASH_TIME)
	tween.tween_callback(ring.queue_free)


## Ударная волна взрыва: оранжево-красный заполненный круг (Polygon2D) и кольцо
## (Line2D) радиусом GRENADE_SHOCKWAVE_RADIUS. Волна расширяется и гаснет за
## GRENADE_SHOCKWAVE_TIME (0.25 с) через Tween, затем удаляется.
func _play_explosion_shockwave(center: Vector2) -> void:
	if get_parent() == null:
		return
	var wave: Node2D = Node2D.new()
	wave.name = "GrenadeShockwave"

	# Заполненный оранжево-красный круг ударной волны.
	var circle: Polygon2D = Polygon2D.new()
	circle.polygon = _make_shockwave_circle(GRENADE_SHOCKWAVE_RADIUS)
	circle.color = GRENADE_SHOCKWAVE_FILL_COLOR
	wave.add_child(circle)

	# Кольцо по краю волны (Line2D, замкнутый контур).
	var ring: Line2D = Line2D.new()
	ring.points = _make_shockwave_circle(GRENADE_SHOCKWAVE_RADIUS)
	ring.closed = true
	ring.width = GRENADE_SHOCKWAVE_RING_WIDTH
	ring.default_color = GRENADE_SHOCKWAVE_RING_COLOR
	ring.joint_mode = Line2D.LINE_JOINT_ROUND
	ring.begin_cap_mode = Line2D.LINE_CAP_ROUND
	ring.end_cap_mode = Line2D.LINE_CAP_ROUND
	ring.antialiased = true
	wave.add_child(ring)

	get_parent().add_child(wave)
	wave.global_position = center
	wave.scale = Vector2.ONE * GRENADE_SHOCKWAVE_START_SCALE
	var tween: Tween = wave.create_tween()
	tween.set_parallel(true)
	tween.tween_property(wave, "scale", Vector2.ONE * GRENADE_SHOCKWAVE_END_SCALE, GRENADE_SHOCKWAVE_TIME)
	tween.tween_property(wave, "modulate:a", 0.0, GRENADE_SHOCKWAVE_TIME)
	tween.finished.connect(wave.queue_free)


## Оставляет на земле тёмное обгоревшее пятно после взрыва гранаты:
## Polygon2D (z_index = -45) с более тёмной сердцевиной, плавно гаснет за 15 с.
func _spawn_grenade_scorch(center: Vector2) -> void:
	if get_parent() == null or not is_inside_tree():
		return
	var phase: float = randf() * TAU
	var scorch: Polygon2D = Polygon2D.new()
	scorch.name = "GrenadeScorch"
	scorch.z_index = SCORCH_Z_INDEX
	scorch.z_as_relative = false
	scorch.color = SCORCH_OUTER_COLOR
	scorch.polygon = _make_scorch_points(SCORCH_RADIUS, phase)
	var core: Polygon2D = Polygon2D.new()
	core.name = "Core"
	core.color = SCORCH_CORE_COLOR
	core.polygon = _make_scorch_points(SCORCH_CORE_RADIUS, phase + 0.7)
	scorch.add_child(core)
	get_parent().add_child(scorch)
	scorch.global_position = center
	var tween: Tween = scorch.create_tween()
	tween.tween_property(scorch, "modulate:a", 0.0, SCORCH_FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(scorch.queue_free)


## Неровный «обгоревший» контур радиуса radius (процедурный шум, без текстур).
func _make_scorch_points(radius: float, phase: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in SCORCH_SEGMENTS:
		var angle: float = TAU * float(i) / float(SCORCH_SEGMENTS)
		var noise: float = sin(angle * 5.0 + phase) * 0.16 + cos(angle * 9.0 + phase * 1.7) * 0.10
		points.append(Vector2.RIGHT.rotated(angle) * radius * (1.0 + noise))
	return points


## Точки окружности радиуса radius для Polygon2D/Line2D.
func _make_shockwave_circle(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in GRENADE_SHOCKWAVE_SEGMENTS:
		var angle: float = TAU * float(i) / float(GRENADE_SHOCKWAVE_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * radius)
	return points


## Ближайший живой враг из группы "enemies" в заданном радиусе (или null).
func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	var range_sq: float = radius * radius
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not node is Node2D:
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var d: float = global_position.distance_squared_to(enemy.global_position)
		if d <= range_sq and d < best_dist:
			best_dist = d
			best = enemy
	return best


## Параметры оружия по ключу (для неизвестного ключа — пистолет).
func get_weapon_stats(weapon_id: String) -> Dictionary:
	return WEAPON_STATS.get(weapon_id, WEAPON_STATS[WEAPON_PISTOL]) as Dictionary


## Урон одной пули оружия с учётом прокачки героя (hero_damage_mult: +20% за уровень)
## и карточки «Сверхзвуковые пули» (+10% урона).
func get_weapon_damage(weapon_id: String) -> int:
	var stats: Dictionary = get_weapon_stats(weapon_id)
	var mult: float = float(GameManager.get_modifier("hero_damage_mult", 1.0))
	if bool(GameManager.get_modifier("supersonic_bullets", false)):
		mult *= SUPERSONIC_DAMAGE_MULTIPLIER
	return maxi(int(round(float(stats.get("damage", 1)) * mult)), 1)


## Интервал между выстрелами активного оружия, сек (модуль «Разведдрон» ускоряет вдвое,
## карточка «Скорострельный затвор» сокращает перезарядку всех пушек на 20%).
func get_weapon_fire_interval() -> float:
	var stats: Dictionary = get_weapon_stats(GameManager.get_active_weapon())
	var interval: float = float(stats.get("interval", 0.65))
	if bool(GameManager.get_modifier("has_drone_module", false)):
		interval *= 0.5
	if bool(GameManager.get_modifier("fast_reload", false)):
		interval *= FAST_RELOAD_MULTIPLIER
	return interval


## Автострельба: раз в интервал активного оружия — залп по ближайшему врагу в радиусе
## AUTO_FIRE_RANGE. Пистолет — одиночный выстрел, дробовик — веер из 5 пуль,
## автомат — очередь из 3 пуль (остальные досылаются в _update_burst).
func _on_auto_fire_tick() -> void:
	if is_dead:
		return
	# Меняем wait_time только при фактической смене интервала (смена оружия,
	# появление дрона), чтобы не сбрасывать фазу таймера каждый выстрел.
	var desired_interval: float = get_weapon_fire_interval()
	if _auto_fire_timer != null and not is_equal_approx(_auto_fire_timer.wait_time, desired_interval):
		_auto_fire_timer.wait_time = desired_interval
	if bullet_scene == null or get_parent() == null:
		return
	var target: Node2D = _find_nearest_enemy(AUTO_FIRE_RANGE)
	if target == null:
		return
	_aim_target = target
	var weapon_id: String = GameManager.get_active_weapon()
	var stats: Dictionary = get_weapon_stats(weapon_id)
	var fire_dir: Vector2 = target.global_position - global_position
	if fire_dir.length_squared() <= 0.0001:
		fire_dir = _last_move_dir
	_spawn_weapon_shot(stats, weapon_id, fire_dir)
	var extra_shots: int = int(stats.get("burst", 1)) - 1
	if extra_shots > 0:
		_burst_shots_left = extra_shots
		_burst_delay_left = float(stats.get("burst_delay", 0.0))
		_burst_stats = stats
		_burst_weapon_id = weapon_id
		_burst_dir = fire_dir.normalized()


## Досылает оставшиеся пули очереди (автомат): пауза burst_delay между пулями.
func _update_burst(delta: float) -> void:
	if _burst_shots_left <= 0:
		return
	if is_dead:
		_burst_shots_left = 0
		return
	_burst_delay_left -= delta
	if _burst_delay_left > 0.0:
		return
	_burst_shots_left -= 1
	# Каждая пуля очереди подхватывает актуальную цель, если она ещё жива.
	var dir: Vector2 = _burst_dir
	if _aim_target != null and is_instance_valid(_aim_target):
		var to_target: Vector2 = _aim_target.global_position - global_position
		if to_target.length_squared() > 0.0001:
			dir = to_target.normalized()
	if not _burst_stats.is_empty():
		_spawn_weapon_shot(_burst_stats, _burst_weapon_id, dir)
		_burst_delay_left = float(_burst_stats.get("burst_delay", 0.0))


## Спавнит пули одного выстрела: pellets штук с разбросом ±spread градусов вокруг base_dir.
## Дробовик раскладывает пули веером равномерно, остальное оружие — случайный разброс.
func _spawn_weapon_shot(stats: Dictionary, weapon_id: String, base_dir: Vector2) -> void:
	if bullet_scene == null or get_parent() == null:
		return
	var pellets: int = maxi(int(stats.get("pellets", 1)), 1)
	var spread_rad: float = deg_to_rad(float(stats.get("spread", 0.0)))
	# «Снайперская кучность»: разброс пуль −45%.
	if bool(GameManager.get_modifier("sniper_accuracy", false)):
		spread_rad *= SNIPER_SPREAD_MULTIPLIER
	var damage: int = get_weapon_damage(weapon_id)
	# Модификаторы пуль героя из карточек Пакета 3 (читаются один раз на выстрел).
	var speed_mult: float = SUPERSONIC_SPEED_MULTIPLIER if bool(GameManager.get_modifier("supersonic_bullets", false)) else 1.0
	var lifetime_mult: float = SNIPER_RANGE_MULTIPLIER if bool(GameManager.get_modifier("sniper_accuracy", false)) else 1.0
	var pierce: int = ARMOR_PIERCING_BONUS if bool(GameManager.get_modifier("armor_piercing", false)) else 0
	var has_ricochet: bool = bool(GameManager.get_modifier("ricochet", false))
	var crit_chance: float = SHOT_CRIT_CHANCE if bool(GameManager.get_modifier("critical_shot", false)) else 0.0
	var lifesteal: int = VAMPIRISM_HEAL if bool(GameManager.get_modifier("vampirism", false)) else 0
	var dir_for_angle: Vector2 = base_dir if base_dir.length_squared() > 0.0001 else _last_move_dir
	var base_angle: float = dir_for_angle.angle()
	for i in pellets:
		var angle: float = base_angle
		if pellets > 1:
			# Веер дробовика: от −spread до +spread равномерно.
			angle = base_angle + spread_rad * (2.0 * float(i) / float(pellets - 1) - 1.0)
		elif spread_rad > 0.0:
			angle = base_angle + randf_range(-spread_rad, spread_rad)
		var shot_dir: Vector2 = Vector2.RIGHT.rotated(angle)
		var instance: Node = bullet_scene.instantiate()
		# Параметры пули задаём до add_child(), чтобы _ready() сразу взял дальность.
		if instance is Bullet:
			var bullet: Bullet = instance as Bullet
			bullet.speed *= speed_mult
			bullet.lifetime_mult = lifetime_mult
			bullet.pierce_left = pierce
			bullet.ricochet = has_ricochet
			bullet.crit_chance = crit_chance
			bullet.crit_multiplier = SHOT_CRIT_MULTIPLIER
			bullet.lifesteal = lifesteal
		get_parent().add_child(instance)
		if instance is Node2D:
			(instance as Node2D).global_position = global_position
		if instance is Bullet:
			(instance as Bullet).launch(shot_dir, damage)
	_play_muzzle_light(base_dir)
	var sound_name: String = str(stats.get("sound", "shoot"))
	var sound_db: float = float(stats.get("volume_db", AUTO_FIRE_SOUND_DB))
	SoundManager.play(sound_name, sound_db, 0.08)


## Программно создаёт спрайт оружия в руках (дочерний Sprite2D на слое WEAPON_Z_INDEX).
func _setup_weapon_visual() -> void:
	if _weapon_sprite != null and is_instance_valid(_weapon_sprite):
		return
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.name = "WeaponSprite"
	# z_as_relative = true: слой оружия складывается со слоем корня Player,
	# поэтому пушка сортируется по Y вместе с телом и скрывается за кронами.
	_weapon_sprite.z_as_relative = true
	_weapon_sprite.z_index = WEAPON_Z_INDEX
	# centered = false: спрайт рисуется от точки «хвата» (offset) — удобно вращать вокруг рук.
	_weapon_sprite.centered = false
	_weapon_sprite.position = WEAPON_HAND_OFFSET
	add_child(_weapon_sprite)
	_apply_weapon_texture(GameManager.get_active_weapon())


## Меняет текстуру оружия в руках под ключ оружия из GameManager.
## Рукоять ставится в точку хвата: offset = (−grip_x, −высота/2), где grip_x —
## положение рукояти в спрайте конкретной пушки (WEAPON_GRIP_X).
func _apply_weapon_texture(weapon_id: String) -> void:
	if _weapon_sprite == null:
		return
	var path: String = str(WEAPON_TEXTURE_PATHS.get(weapon_id, WEAPON_TEXTURE_PATHS[WEAPON_PISTOL]))
	var texture: Texture2D = load(path) as Texture2D
	_weapon_sprite.texture = texture
	if texture != null:
		var grip_x: float = float(WEAPON_GRIP_X.get(weapon_id, 4.0))
		_weapon_sprite.offset = Vector2(-grip_x, -float(texture.get_height()) * 0.5)


## HUD купил/выбрал другое оружие: обновляем спрайт и сбрасываем незаконченную очередь.
func _on_weapon_changed(weapon_id: String) -> void:
	_apply_weapon_texture(weapon_id)
	_burst_shots_left = 0
	_burst_delay_left = 0.0


## Прокачка героя изменилась (окно «Герой» в HUD): применяем бонусы к игроку на лету.
func _on_hero_upgrades_changed(_upgrades: Dictionary) -> void:
	_apply_hero_upgrades()


## Применяет «Здоровье героя» (hero_hp_bonus: +25 макс. HP за уровень).
## Прибавка сразу лечит на ту же величину, чтобы игрок не оставался с «дыркой» в HP.
func _apply_hero_upgrades() -> void:
	if _base_max_hp <= 0:
		return
	var bonus: int = int(GameManager.get_modifier("hero_hp_bonus", 0))
	var new_max: int = _base_max_hp + bonus
	if new_max == max_hp:
		return
	var delta_hp: int = new_max - max_hp
	max_hp = new_max
	if delta_hp > 0 and not is_dead:
		current_hp = mini(current_hp + delta_hp, max_hp)
	current_hp = mini(current_hp, max_hp)
	_refresh_hp_bar()
	player_hp_changed.emit(current_hp, max_hp)


## Прицеливание оружия в руках: плавно доворачивает спрайт к ближайшему зомби
## (нет цели — по направлению движения). flip_v удерживает оружие «не вверх ногами»
## при прицеливании влево.
func _update_weapon_aim(delta: float) -> void:
	if _weapon_sprite == null:
		return
	_aim_refresh_left -= delta
	if _aim_refresh_left <= 0.0:
		_aim_refresh_left = WEAPON_AIM_REFRESH_INTERVAL
		_aim_target = _find_nearest_enemy(AUTO_FIRE_RANGE)
	# Рукоять всегда в руках: при развороте персонажа влево зеркалим позицию оружия.
	var facing_left: bool = _sprite != null and _sprite.flip_h
	_weapon_sprite.position = Vector2(-WEAPON_HAND_OFFSET.x if facing_left else WEAPON_HAND_OFFSET.x, WEAPON_HAND_OFFSET.y)
	var aim_dir: Vector2 = _last_move_dir
	if _aim_target != null and is_instance_valid(_aim_target):
		var to_target: Vector2 = _aim_target.global_position - global_position
		if to_target.length_squared() > 0.0001:
			aim_dir = to_target.normalized()
	if aim_dir.length_squared() <= 0.0001:
		return
	var target_angle: float = aim_dir.angle()
	_weapon_sprite.rotation = lerp_angle(_weapon_sprite.rotation, target_angle, clampf(WEAPON_AIM_TURN_SPEED * delta, 0.0, 1.0))
	# Взгляд вправо (cos >= 0) — пушка нормальная; взгляд влево (cos < 0) —
	# переворачиваем спрайт вертикально, чтобы оружие не было вверх ногами.
	_weapon_sprite.flip_v = cos(_weapon_sprite.rotation) < 0.0


## Создаёт PointLight2D вспышки у оружия (радиальный градиент, аддитивный режим).
func _build_muzzle_light() -> void:
	if _muzzle_light != null and is_instance_valid(_muzzle_light):
		return
	if has_node("MuzzleLight"):
		_muzzle_light = get_node("MuzzleLight") as PointLight2D
		if _muzzle_light != null:
			return
	_muzzle_light = PointLight2D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.texture = _make_radial_light_texture(MUZZLE_LIGHT_TEXTURE_SIZE, MUZZLE_LIGHT_GRADIENT_STOPS)
	_muzzle_light.color = MUZZLE_LIGHT_COLOR
	_muzzle_light.energy = 0.0
	_muzzle_light.texture_scale = MUZZLE_LIGHT_TEXTURE_SCALE
	_muzzle_light.blend_mode = Light2D.BLEND_MODE_ADD
	_muzzle_light.enabled = false
	add_child(_muzzle_light)


## Радиальная текстура света (белый градиент по точкам [offset, alpha], alpha = 0 на краю).
func _make_radial_light_texture(size: int, stops: Array) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	for stop in stops:
		var data: Array = stop as Array
		var offset: float = float(data[0])
		if offset <= 0.0 or offset >= 1.0:
			continue
		gradient.add_point(offset, Color(1.0, 1.0, 1.0, float(data[1])))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = size
	texture.height = size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Вспыхивает светом у оружия в сторону выстрела на 0.06 с и плавно гасит его.
func _play_muzzle_light(dir: Vector2) -> void:
	if _muzzle_light == null or not is_instance_valid(_muzzle_light) or not is_inside_tree():
		return
	var aim: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else _last_move_dir
	_muzzle_light.global_position = global_position + aim * MUZZLE_LIGHT_OFFSET
	if _muzzle_light_tween != null and _muzzle_light_tween.is_valid():
		_muzzle_light_tween.kill()
	_muzzle_light.enabled = true
	_muzzle_light.energy = MUZZLE_LIGHT_ENERGY
	_muzzle_light_tween = create_tween()
	_muzzle_light_tween.tween_property(_muzzle_light, "energy", 0.0, MUZZLE_LIGHT_TIME)
	_muzzle_light_tween.tween_callback(_on_muzzle_light_finished)


## Гасит PointLight2D после завершения короткой вспышки.
func _on_muzzle_light_finished() -> void:
	if _muzzle_light != null and is_instance_valid(_muzzle_light):
		_muzzle_light.enabled = false


## Возвращает Timer автострельбы с именем "AutoFireTimer" (берёт существующий или создаёт).
func _setup_auto_fire_timer() -> Timer:
	var timer: Timer = get_node_or_null("AutoFireTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "AutoFireTimer"
		add_child(timer)
	timer.wait_time = get_weapon_fire_interval()
	timer.one_shot = false
	timer.autostart = true
	# autostart читается только при входе в дерево (в _ready таймера), поэтому стартуем явно.
	if timer.is_stopped():
		timer.start()
	if not timer.timeout.is_connected(_on_auto_fire_tick):
		timer.timeout.connect(_on_auto_fire_tick)
	return timer


## Обновляет компактный бейдж рюкзака над головой: иконки ресурсов 9x9 и подпись.
## Только один тип — одна иконка и «N/M»; дерево и лом вместе — обе иконки и
## «дерево+лом/всего» (например, «5+5/10»).
func _update_backpack_visuals() -> void:
	if _backpack_anchor == null:
		return
	_ensure_backpack_badge()
	if _backpack_badge == null:
		return
	if backpack.is_empty():
		_backpack_badge.visible = false
		return
	_backpack_badge.visible = true
	var wood_count: int = _count_backpack_type(GameManager.RES_WOOD)
	var scrap_count: int = backpack.size() - wood_count
	var icon_key: String = _badge_icon_key(wood_count, scrap_count)
	if icon_key != _backpack_badge_icon_key:
		_set_backpack_badge_icons(icon_key)
	var capacity: int = get_max_capacity()
	if wood_count > 0 and scrap_count > 0:
		_backpack_badge_label.text = "%d+%d/%d" % [wood_count, scrap_count, capacity]
	else:
		_backpack_badge_label.text = "%d/%d" % [backpack.size(), capacity]
	_layout_backpack_badge()


## Создаёт компактный бейдж (тёмная плашка + иконка + счётчик) один раз.
func _ensure_backpack_badge() -> void:
	if _backpack_badge != null and is_instance_valid(_backpack_badge):
		return
	if _backpack_anchor == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "BackpackBadge"
	# Плашка рюкзака на том же Y-сортируемом слое, что и персонаж (см. BADGE_Z_INDEX).
	panel.z_as_relative = true
	panel.z_index = BADGE_Z_INDEX
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BADGE_BG_COLOR
	style.border_color = BADGE_BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = float(BADGE_PADDING)
	style.content_margin_right = float(BADGE_PADDING)
	style.content_margin_top = float(BADGE_PADDING)
	style.content_margin_bottom = float(BADGE_PADDING)
	panel.add_theme_stylebox_override("panel", style)
	_backpack_badge_row = HBoxContainer.new()
	_backpack_badge_row.name = "Row"
	_backpack_badge_row.add_theme_constant_override("separation", BADGE_ICON_GAP)
	_backpack_badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_backpack_badge_row)
	_backpack_badge_label = Label.new()
	_backpack_badge_label.name = "Count"
	_backpack_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_backpack_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_backpack_badge_label.add_theme_font_size_override("font_size", BADGE_FONT_SIZE)
	_backpack_badge_label.add_theme_color_override("font_color", BADGE_TEXT_COLOR)
	_backpack_badge_label.add_theme_color_override("font_outline_color", BADGE_TEXT_OUTLINE_COLOR)
	_backpack_badge_label.add_theme_constant_override("outline_size", BADGE_TEXT_OUTLINE_SIZE)
	_backpack_badge_row.add_child(_backpack_badge_label)
	panel.visible = false
	_backpack_anchor.add_child(panel)
	_backpack_badge = panel


## Иконка ресурса 9x9 внутри бейджа: текстура или цветной квадрат-плейсхолдер.
func _make_badge_icon(res_type: String) -> Control:
	var texture: Texture2D = wood_icon if res_type == GameManager.RES_WOOD else scrap_icon
	if texture != null:
		var sprite: TextureRect = TextureRect.new()
		sprite.name = "Icon"
		sprite.texture = texture
		sprite.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return sprite
	var square: ColorRect = ColorRect.new()
	square.name = "Icon"
	square.color = WOOD_COLOR if res_type == GameManager.RES_WOOD else SCRAP_COLOR
	square.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	square.size = Vector2(ICON_SIZE, ICON_SIZE)
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return square


## Пересобирает набор иконок бейджа: "wood", "scrap" или "mixed" (обе иконки).
func _set_backpack_badge_icons(icon_key: String) -> void:
	_backpack_badge_icon_key = icon_key
	for icon in _backpack_badge_icons:
		if icon != null and is_instance_valid(icon):
			if icon.get_parent() == _backpack_badge_row:
				_backpack_badge_row.remove_child(icon)
			icon.queue_free()
	_backpack_badge_icons.clear()
	var types: Array[String] = []
	if icon_key == "mixed":
		types = [GameManager.RES_WOOD, GameManager.RES_SCRAP]
	else:
		types = [icon_key]
	for i in types.size():
		var icon: Control = _make_badge_icon(types[i])
		_backpack_badge_row.add_child(icon)
		_backpack_badge_row.move_child(icon, i)
		_backpack_badge_icons.append(icon)


## Ключ набора иконок бейджа по содержимому рюкзака.
func _badge_icon_key(wood_count: int, scrap_count: int) -> String:
	if wood_count > 0 and scrap_count > 0:
		return "mixed"
	if scrap_count > 0:
		return GameManager.RES_SCRAP
	return GameManager.RES_WOOD


## Количество ресурса указанного типа в рюкзаке.
func _count_backpack_type(res_type: String) -> int:
	var count: int = 0
	for res in backpack:
		if res == res_type:
			count += 1
	return count


## Ставит бейдж над головой по центру персонажа: якорь рюкзака зеркалится по X
## при развороте (position.x = ±base_x), поэтому компенсируем его сдвиг по X.
func _layout_backpack_badge() -> void:
	if _backpack_badge == null or _backpack_anchor == null:
		return
	_backpack_badge.reset_size()
	var top_y: float = BADGE_Y_OFFSET - _backpack_anchor.position.y
	var center_x: float = -_backpack_anchor.position.x - _backpack_badge.size.x * 0.5
	_backpack_badge.position = Vector2(center_x, top_y)
