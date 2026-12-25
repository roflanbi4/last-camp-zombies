class_name Campfire
extends StaticBody2D
## Главный объект обороны в центре лагеря — «костёр».
##
## Физический слой: 1 (World) — задаётся в коде.
## Группа: "campfire" (добавляется в _ready).
## Хранит HP, уведомляет UI сигналами hp_changed / campfire_destroyed,
## принимает урон через take_damage() и лечится через heal().
## Отклик на удар — лёгкое мигание (modulate) и тряска дочернего узла
## "Visual" через Tween (без шейдеров, для веб-сборки).

## Слой 1 = World => битовое значение 1.
const WORLD_LAYER_BIT: int = 1
const CAMPFIRE_GROUP: String = "campfire"

## Параметры визуального отклика на урон: короткая ярко-белая вспышка
## (как у зомби, 0.08 с через Tween) + лёгкая тряска визуала.
const HIT_FLASH_COLOR: Color = Color(2.2, 2.2, 2.2)
const HIT_FLASH_TIME: float = 0.08
const SHAKE_OFFSET: float = 3.0
const SHAKE_STEP_TIME: float = 0.05
const DESTROY_FADE_COLOR: Color = Color(0.35, 0.30, 0.30, 0.8)
const DESTROY_FADE_TIME: float = 0.3

## Живая пульсация огня: скорость (рад/с), амплитуда масштаба и яркости.
const PULSE_SPEED: float = 6.0
const PULSE_SCALE_AMOUNT: float = 0.05
const PULSE_BRIGHTNESS: float = 0.12
## Тёплый оранжевый ореол света вокруг костра (PointLight2D, аддитивный).
const HALO_COLOR: Color = Color(1.0, 0.55, 0.18, 1.0)
const HALO_ENERGY: float = 1.35
## Текстура света 128x128: плавный радиальный градиент до самого края.
const HALO_TEXTURE_SIZE: int = 128
## Точки градиента [offset, alpha]: мягкое затухание, alpha = 0 на границе —
## ночью нет резкой круглой «ступеньки» по краю ореола.
const HALO_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.22, 0.86],
	[0.45, 0.60],
	[0.68, 0.30],
	[0.85, 0.10],
	[1.0, 0.0],
]
## Масштаб текстуры света: радиус ореола = HALO_TEXTURE_SIZE * scale / 2.
const HALO_TEXTURE_SCALE: float = 2.0
## Искры от костра: оранжевые частицы, летящие вверх (CPUParticles2D).
const SPARK_TEXTURE_PATH: String = "res://assets/sprites/particle_spark.png"
const SPARK_AMOUNT: int = 14
const SPARK_LIFETIME: float = 1.6
const SPARK_PREPROCESS: float = 1.0
const SPARK_EMISSION_RADIUS: float = 6.0
const SPARK_SPREAD_DEG: float = 26.0
const SPARK_VELOCITY_MIN: float = 14.0
const SPARK_VELOCITY_MAX: float = 36.0
## Лёгкая отрицательная гравитация: искры продолжают дрейфовать вверх.
const SPARK_GRAVITY: Vector2 = Vector2(0.0, -22.0)
const SPARK_SCALE_MIN: float = 1.5
const SPARK_SCALE_MAX: float = 3.0
const SPARK_OFFSET: Vector2 = Vector2(0.0, -6.0)
## Градиент цвета искры: жёлто-оранжевая -> красная -> прозрачная.
const SPARK_RAMP_OFFSETS: Array[float] = [0.0, 0.4, 0.75, 1.0]
const SPARK_RAMP_COLORS: Array[Color] = [
	Color(1.0, 0.85, 0.35, 1.0),
	Color(1.0, 0.55, 0.15, 0.95),
	Color(0.85, 0.25, 0.08, 0.60),
	Color(0.30, 0.10, 0.05, 0.0),
]
## Вытоптанная площадка лагеря под костром (рисуется программно, без .tscn).
## z_index = -50: выше фона земли (-100), но ниже объектов базы.
## Пакет 6: радиус 255 px — все 9 построек круговой раскладки (до 230 px от
## Костра) стоят внутри расчищенного лагеря.
const GROUND_PATCH_Z_INDEX: int = -50
const GROUND_PATCH_RADIUS: float = 255.0
const GROUND_PATCH_SEGMENTS: int = 32
## Чёткий тёмный пиксельный контур по краю поляны: ширина и цвет.
const GROUND_PATCH_OUTLINE_COLOR: Color = Color(0.10, 0.07, 0.04, 0.78)
const GROUND_PATCH_OUTLINE_WIDTH: float = 5.0
## Шаг сетки, к которому привязываются вершины (пиксельный «ступенчатый» край).
const GROUND_PATCH_PIXEL_SNAP: float = 4.0
## Три концентрических кольца тёплого коричневого цвета — вытоптанная поляна
## вокруг костра (радиус 230 px). Альфа повышена для контраста с тёмным лесом.
const GROUND_PATCH_RINGS: Array = [
	{"radius": GROUND_PATCH_RADIUS, "color": Color(0.29, 0.21, 0.13, 0.44)},
	{"radius": 185.0, "color": Color(0.36, 0.26, 0.16, 0.58)},
	{"radius": 140.0, "color": Color(0.45, 0.33, 0.20, 0.70)},
]

## 4 декоративных столба-фонаря по симметричным углам поляны: тёплые PointLight2D
## обозначают границы безопасной зоны лагеря.
const LAMPS_NODE_NAME: String = "BaseLamps"
## Смещения фонарей относительно Костра, px: 4 угла форпоста — две зеркальные
## пары по X, верхняя (−175) и нижняя (205). Позиции подобраны так, чтобы фонарь
## не наезжал на надпись/рамку ни одного слота постройки (мин. зазор до слота —
## 141 px: (−245, −175) ↔ ловушка (−145, −75) и (245, −175) ↔ пулемёт (145, −75)).
const LAMP_OFFSETS: Array[Vector2] = [
	Vector2(-245.0, -175.0),
	Vector2(245.0, -175.0),
	Vector2(-245.0, 205.0),
	Vector2(245.0, 205.0),
]
## Слой фонарей: над поляной и фоном-декором (-10), но под персонажами и постройками (0).
const LAMP_Z_INDEX: int = -4
const LAMP_POST_WIDTH: float = 4.0
const LAMP_POST_HEIGHT: float = 24.0
const LAMP_POST_COLOR: Color = Color(0.27, 0.19, 0.12, 1.0)
const LAMP_POST_BASE_COLOR: Color = Color(0.18, 0.12, 0.08, 1.0)
const LAMP_FRAME_COLOR: Color = Color(0.16, 0.12, 0.09, 1.0)
const LAMP_LANTERN_SIZE: float = 6.0
const LAMP_LANTERN_COLOR: Color = Color(1.0, 0.82, 0.40, 1.0)
const LAMP_LANTERN_CORE_COLOR: Color = Color(1.0, 0.97, 0.80, 1.0)
const LAMP_SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.35)
## Тёплый свет фонаря: радиус ~46 px (64 * 1.45 / 2), аддитивный режим.
const LAMP_LIGHT_COLOR: Color = Color(1.0, 0.70, 0.35, 1.0)
const LAMP_LIGHT_ENERGY: float = 0.85
const LAMP_LIGHT_TEXTURE_SIZE: int = 64
const LAMP_LIGHT_TEXTURE_SCALE: float = 1.45
const LAMP_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.35, 0.70],
	[0.65, 0.32],
	[0.85, 0.10],
	[1.0, 0.0],
]

## Группа зон постройки (BuildZone): по ней проверяются зазоры доп. слотов.
const BUILD_ZONE_GROUP: String = "build_zone"

## --- Пакет 6: круговая планировка всей базы (программно, .tscn не меняем) ---
## При старте забега Campfire выравнивает существующие узлы Main.tscn по трём
## кольцам обороны относительно своего global_position и добавляет 3 слота,
## замыкающие круг. Все смещения — от Костра, px:
##   Внутренний круг (логистика):   склад (−85, 10), рабочий (−125, 120),
##                                  мастерская (125, 120);
##   Средний круг (огневые точки):  пулемёт С (0, −135), огнемёт Ю (0, 145),
##                                  эл.-ловушка СЗ (−145, −75);
##   Внешний периметр (баррикады):  восточная (225, 10), западная (−225, 10),
##                                  северная (0, −230) перед северным пулемётом;
##   Доп. пулемёт СВ (145, −75)     — зеркально ловушке слева.
## Минимальный зазор между центрами любых двух слотов — 95.0 px
## (пулемёт (0, −135) ↔ северная баррикада (0, −230)).
## Имена — реальные имена узлов сцены Main.tscn (StorageZone, BuildWorkerTent,
## BuildElectricTrap и т.д.).
const BASE_LAYOUT: Array[Dictionary] = [
	{"node": "StorageZone", "offset": Vector2(-85.0, 10.0)},
	{"node": "BuildWorkerTent", "offset": Vector2(-125.0, 120.0)},
	{"node": "BuildWorkshop", "offset": Vector2(125.0, 120.0)},
	{"node": "BuildMachineGun", "offset": Vector2(0.0, -135.0)},
	{"node": "BuildFlamethrower", "offset": Vector2(0.0, 145.0)},
	{"node": "BuildElectricTrap", "offset": Vector2(-145.0, -75.0)},
	{"node": "BuildBarricade", "offset": Vector2(225.0, 10.0)},
]
## Симметричные позиции уже существующих узлов базы (альтернативные имена
## узлов в Main.tscn: Storage, BuildWorker, BuildTrap и т.д.). Смещения — от
## Костра, px; раскладывает _arrange_existing_base_nodes(). Отсутствующие узлы
## молча пропускаются.
const EXISTING_BASE_NODES_LAYOUT: Array[Dictionary] = [
	{"node": "Storage", "offset": Vector2(-85.0, 10.0)},
	{"node": "BuildWorker", "offset": Vector2(-125.0, 120.0)},
	{"node": "BuildWorkshop", "offset": Vector2(125.0, 120.0)},
	{"node": "BuildMachineGun", "offset": Vector2(0.0, -135.0)},
	{"node": "BuildFlamethrower", "offset": Vector2(0.0, 145.0)},
	{"node": "BuildTrap", "offset": Vector2(-145.0, -75.0)},
	{"node": "BuildBarricade", "offset": Vector2(225.0, 10.0)},
]
## Смещения 3 дополнительных слотов (замыкают круговую оборону).
## Восточный пулемёт (145, −75) — зеркало ловушки слева; западная баррикада
## (−225, 10) — зеркало восточной (прикрывает левый фланг за складом);
## северная баррикада (0, −230) стоит перед северным пулемётом и держит толпу
## под его огнём.
const EXTRA_MG_OFFSET: Vector2 = Vector2(145.0, -75.0)
const EXTRA_WEST_BARRICADE_OFFSET: Vector2 = Vector2(-225.0, 10.0)
const EXTRA_NORTH_BARRICADE_OFFSET: Vector2 = Vector2(0.0, -230.0)
## План создания слотов: offset — смещение от Костра, kind — метка типа слота
## ("barricade" / "machine_gun" / "turret"), index — номер в имени узла
## (баррикады: BuildBarricadeExtra{N}, турель: EXTRA_TURRET_NODE_NAME).
const EXTRA_SLOT_SPECS: Array[Dictionary] = [
	{"offset": Vector2(145.0, -75.0), "kind": "machine_gun", "index": 1},
	{"offset": Vector2(-225.0, 10.0), "kind": "barricade", "index": 1},
	{"offset": Vector2(0.0, -230.0), "kind": "barricade", "index": 2},
]
## Параметры новых слотов — как у базовых слотов из Main.tscn.
## ВАЖНО: ключ типа турели для BuildZone — "machinegun" (без подчёркивания):
## именно его знает BuildZone._display_name() и общий счётчик построек;
## "machine_gun" (метка слота в EXTRA_SLOT_SPECS) дал бы сырой ключ в подписи.
const EXTRA_BARRICADE_BUILDING: String = "barricade"
const EXTRA_BARRICADE_WOOD_COST: int = 10
const EXTRA_BARRICADE_SCRAP_COST: int = 0
const EXTRA_TURRET_BUILDING: String = "machinegun"
const EXTRA_TURRET_WOOD_COST: int = 20
const EXTRA_TURRET_SCRAP_COST: int = 10
const BARRICADE_SCENE_PATH: String = "res://scenes/Barricade.tscn"
const EXTRA_TURRET_SCENE_PATH: String = "res://scenes/MachineGunTurret.tscn"
## Минимальный зазор между новым слотом и любым существующим слотом/костром, px.
## Страховочный порог 94 px: фактический минимум раскладки — 95.0 px
## (пулемёт (0, −135) ↔ северная баррикада (0, −230)); порог ловит наложения,
## если раскладку или Main.tscn изменят так, что слоты столкнутся.
const EXTRA_SLOT_MIN_DISTANCE: float = 94.0
## Имя дополнительного слота турели (по нему проверяем, что слоты уже созданы).
const EXTRA_TURRET_NODE_NAME: String = "BuildTurretExtra1"

## «Форсаж Костра»: стоимость в дереве, лечение, длительность и множитель радиуса света.
const FUEL_COST_WOOD: int = 15
const FUEL_HEAL_AMOUNT: int = 50
const FUEL_BOOST_DURATION: float = 6.0
const FUEL_LIGHT_MULTIPLIER: float = 1.5
## Добавка к энергии ореола света, пока действует форсаж.
const FUEL_ENERGY_BONUS: float = 0.45
## Поджог зомби при форсаже: радиус (расширенный радиус ореола, px), тик и урон за тик.
const FUEL_BURN_RADIUS: float = 190.0
const FUEL_BURN_TICK: float = 0.5
const FUEL_BURN_DAMAGE: int = 10
const ENEMIES_GROUP: String = "enemies"

## «Шоковая волна» (карточка campfire_shockwave): при получении урона Костёр
## раз в SHOCKWAVE_COOLDOWN секунд испускает волну радиусом SHOCKWAVE_RADIUS,
## отбрасывающую зомби назад.
const SHOCKWAVE_RADIUS: float = 160.0
const SHOCKWAVE_COOLDOWN: float = 10.0
const SHOCKWAVE_KNOCKBACK_DISTANCE: float = 70.0
const SHOCKWAVE_FADE_TIME: float = 0.3
const SHOCKWAVE_COLOR: Color = Color(1.0, 0.85, 0.4, 0.8)
const SHOCKWAVE_RING_WIDTH: float = 4.0
const SHOCKWAVE_SEGMENTS: int = 32
## Громкость синтезированного звука ударной волны, дБ.
const SHOCKWAVE_SOUND_DB: float = -4.0
## «Густой туман» (ночной модификатор): множитель радиуса света Костра (−30%).
const FOG_LIGHT_MULTIPLIER: float = 0.7

## Компактная оранжево-красная полоска HP над костром (видна, когда HP < максимума).
const HP_BAR_WIDTH: float = 44.0
const HP_BAR_HEIGHT: float = 5.0
const HP_BAR_OFFSET_Y: float = -42.0
const HP_BAR_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.72)
const HP_BAR_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
const HP_BAR_FULL_COLOR: Color = Color(1.0, 0.52, 0.12, 1.0)
const HP_BAR_EMPTY_COLOR: Color = Color(0.85, 0.12, 0.08, 1.0)

## Тонкая оранжево-золотая полоска остатка «Форсажа Костра» под костром (44x4 px).
## Появляется во время активного форсажа и плавно тает за FUEL_BOOST_DURATION (6.0 с).
const FUEL_BAR_WIDTH: float = 44.0
const FUEL_BAR_HEIGHT: float = 4.0
const FUEL_BAR_OFFSET_Y: float = 28.0
const FUEL_BAR_Z_INDEX: int = 6
const FUEL_BAR_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
const FUEL_BAR_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
const FUEL_BAR_FILL_COLOR: Color = Color(1.0, 0.68, 0.15, 1.0)

## Максимальный запас прочности костра.
## Баланс (Пакет 4): 500 -> 320 — защита базы должна держать в напряжении,
## а прокачка «Укрепление Костра» иметь смысл.
@export var max_hp: int = 320

## Текущий запас прочности (инициализируется в _ready из max_hp).
var current_hp: int = 0

## Сигнал об изменении HP (для полосы здоровья костра в HUD).
signal hp_changed(current_hp: int, max_hp: int)
## Сигнал о получении урона (для плавной вспышки красной рамки в HUD).
signal damaged(amount: int)
## Сигнал о полном разрушении костра (Game Over).
signal campfire_destroyed

var _is_destroyed: bool = false
var _hit_tween: Tween = null
var _base_visual_position: Vector2 = Vector2.ZERO
## Фаза пульсации огня.
var _pulse_time: float = 0.0
## Случайное смещение для органичного края вытоптанной площадки (разное на каждой игре).
var _ground_seed: float = 0.0
## Пакет 5: план дополнительных слотов обороны, построенный в _ready и
## реализованный отложенно (call_deferred) в _create_extra_build_slots.
## Элемент: {"global_pos": Vector2, "kind": "barricade"|"machine_gun"|"turret", "index": int}.
var _extra_slot_plan: Array[Dictionary] = []
## Ореол света вокруг костра (создаётся программно в _ready).
var _halo: PointLight2D = null
## Искры от костра (CPUParticles2D, создаётся программно в _ready).
var _sparks: CPUParticles2D = null
## Полоска HP над костром: корневой узел и цветная заливка.
var _hp_bar: Node2D = null
var _hp_bar_fill: ColorRect = null
## Полоска остатка «Форсажа» под костром: корневой узел и цветная заливка.
var _fuel_bar: Node2D = null
var _fuel_bar_fill: ColorRect = null
## Остаток «Форсажа Костра», сек (0.0 — не активен).
var _fuel_boost_left: float = 0.0
## Таймер периодического поджога зомби во время форсажа.
var _fuel_burn_timer: Timer = null
## Остаток перезарядки «Шоковой волны», сек (0.0 — готова).
var _shockwave_cooldown_left: float = 0.0
## Последний применённый texture_scale ореола (чтобы не пересчитывать каждый кадр).
var _halo_scale_applied: float = -1.0

## Необязательный визуальный узел, который трясётся при ударе.
@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D


func _ready() -> void:
	# Строго фиксируем слой 1 (World).
	collision_layer = WORLD_LAYER_BIT
	add_to_group(CAMPFIRE_GROUP)
	# Y-сортировка корневого узла сцены: персонажи и постройки (с z_index = 0)
	# перекрываются по высоте, а плоские наземные объекты (z = -5) всегда под ними.
	if get_parent() is Node2D:
		(get_parent() as Node2D).y_sort_enabled = true
	if _visual != null:
		_base_visual_position = _visual.position
	# Сид задаём до постройки поляны: край каждый раз разный, но контур и кольца совпадают.
	_ground_seed = randf_range(0.0, TAU)
	_build_ground_patch()
	# Пакет 6: круговая планировка базы. Фонари ставятся сразу (фиксированные
	# смещения LAMP_OFFSETS), а выравнивание узлов Main.tscn по кольцам обороны и
	# создание 3 доп. слотов — отложенно: в _ready родитель ещё занят настройкой
	# детей, и add_child/смена позиций соседей там недопустимы.
	_build_base_lamps()
	_apply_base_layout.call_deferred()
	_arrange_existing_base_nodes.call_deferred()
	_build_halo()
	_build_sparks()
	# Мета-бонус HP из GameManager (campfire_hp_lvl) применяется к забегу.
	max_hp += int(GameManager.get_modifier("campfire_hp_bonus", 0))
	current_hp = max_hp
	_build_hp_bar()
	_build_fuel_bar()
	_fuel_burn_timer = _setup_fuel_burn_timer()
	# Первый hp_changed шлём отложенно: HUD главной сцены успевает подключиться
	# к сигналу в своём _ready (он выполняется после _ready этого узла).
	_announce_hp.call_deferred()


## Живая пульсация огня: масштаб/яркость визуала и энергия ореола по sin().
func _process(delta: float) -> void:
	# Перезарядка «Шоковой волны» тикает всегда, даже при низком HP.
	if _shockwave_cooldown_left > 0.0:
		_shockwave_cooldown_left = maxf(_shockwave_cooldown_left - delta, 0.0)
	if _is_destroyed:
		return
	# Отсчёт «Форсажа Костра»: по истечении возвращаем радиус света и гасим поджог.
	if _fuel_boost_left > 0.0:
		_fuel_boost_left = maxf(_fuel_boost_left - delta, 0.0)
		if _fuel_boost_left <= 0.0:
			_end_fuel_boost()
	_refresh_fuel_bar()
	_pulse_time += delta
	var wave: float = sin(_pulse_time * PULSE_SPEED)
	if _visual != null:
		var scale_factor: float = 1.0 + wave * PULSE_SCALE_AMOUNT
		_visual.scale = Vector2(scale_factor, scale_factor)
		# Тёплое «дыхание» яркости: чуть желтее на пике, чуть краснее в спаде.
		var heat: float = wave * 0.5 + 0.5
		_visual.modulate = Color(1.0, 0.90 + 0.10 * heat, 0.80 + 0.20 * heat)
	_update_halo_scale()
	if _halo != null:
		var boost_bonus: float = FUEL_ENERGY_BONUS if _fuel_boost_left > 0.0 else 0.0
		_halo.energy = HALO_ENERGY + wave * PULSE_BRIGHTNESS + boost_bonus


## Создаёт тёплый оранжевый ореол света вокруг костра (радиальный градиент).
## GradientTexture2D + PointLight2D в режиме ADD — без шейдеров, дружелюбно к вебу.
func _build_halo() -> void:
	if _halo != null and is_instance_valid(_halo):
		return
	if has_node("Halo"):
		_halo = get_node("Halo") as PointLight2D
		if _halo != null:
			return
	var gradient: Gradient = _make_alpha_gradient(HALO_GRADIENT_STOPS)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = HALO_TEXTURE_SIZE
	texture.height = HALO_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_halo = PointLight2D.new()
	_halo.name = "Halo"
	_halo.texture = texture
	_halo.color = HALO_COLOR
	_halo.energy = HALO_ENERGY
	_halo.texture_scale = HALO_TEXTURE_SCALE
	_halo.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_halo)


## Создаёт CPUParticles2D с оранжевыми искрами, летящими вверх от костра.
func _build_sparks() -> void:
	if _sparks != null and is_instance_valid(_sparks):
		return
	if has_node("Sparks"):
		_sparks = get_node("Sparks") as CPUParticles2D
		if _sparks != null:
			return
	_sparks = CPUParticles2D.new()
	_sparks.name = "Sparks"
	_sparks.texture = load(SPARK_TEXTURE_PATH) as Texture2D
	_sparks.amount = SPARK_AMOUNT
	_sparks.lifetime = SPARK_LIFETIME
	_sparks.one_shot = false
	_sparks.preprocess = SPARK_PREPROCESS
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = SPARK_EMISSION_RADIUS
	_sparks.direction = Vector2(0.0, -1.0)
	_sparks.spread = SPARK_SPREAD_DEG
	_sparks.gravity = SPARK_GRAVITY
	_sparks.initial_velocity_min = SPARK_VELOCITY_MIN
	_sparks.initial_velocity_max = SPARK_VELOCITY_MAX
	_sparks.scale_amount_min = SPARK_SCALE_MIN
	_sparks.scale_amount_max = SPARK_SCALE_MAX
	_sparks.color = Color.WHITE
	_sparks.color_ramp = _make_gradient(SPARK_RAMP_OFFSETS, SPARK_RAMP_COLORS)
	_sparks.position = SPARK_OFFSET
	_sparks.z_index = 2
	add_child(_sparks)


## Радиальный градиент белого цвета по точкам [offset, alpha] (alpha = 0 на краю).
func _make_alpha_gradient(stops: Array) -> Gradient:
	var offsets: Array[float] = []
	var colors: Array[Color] = []
	for stop in stops:
		var data: Array = stop as Array
		offsets.append(float(data[0]))
		colors.append(Color(1.0, 1.0, 1.0, float(data[1])))
	return _make_gradient(offsets, colors)


## Строит Gradient по смещениям и цветам: крайние точки задаются явно,
## промежуточные добавляются через add_point (без рассинхрона массивов).
func _make_gradient(offsets: Array[float], colors: Array[Color]) -> Gradient:
	var gradient: Gradient = Gradient.new()
	var count: int = mini(offsets.size(), colors.size())
	if count <= 0:
		return gradient
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[count - 1])
	for i in range(1, count - 1):
		gradient.add_point(offsets[i], colors[i])
	return gradient


## Создаёт под костром круглую вытоптанную площадку (три концентрических Polygon2D),
## чтобы территория базы визуально отделялась от тёмного леса вокруг.
## Кладётся в родителя (а не в сам костёр), чтобы вспышка/затемнение костра её не красили.
func _build_ground_patch() -> void:
	if has_node("TrampledGround"):
		return
	var patch: Node2D = Node2D.new()
	patch.name = "TrampledGround"
	patch.z_index = GROUND_PATCH_Z_INDEX
	# Тёмный контур-обводка по краю поляны: чёткая пиксельная граница безопасной зоны.
	var outline: Polygon2D = Polygon2D.new()
	outline.name = "Edge"
	outline.polygon = _make_organic_points(GROUND_PATCH_RADIUS + GROUND_PATCH_OUTLINE_WIDTH)
	outline.color = GROUND_PATCH_OUTLINE_COLOR
	patch.add_child(outline)
	for ring in GROUND_PATCH_RINGS:
		var data: Dictionary = ring as Dictionary
		var circle: Polygon2D = Polygon2D.new()
		circle.polygon = _make_organic_points(float(data["radius"]))
		circle.color = data["color"] as Color
		patch.add_child(circle)
	patch.position = position
	if get_parent() != null:
		# Родитель в _ready ещё занят настройкой детей — добавляем отложенно.
		get_parent().add_child.call_deferred(patch)
	else:
		add_child(patch)


func _make_organic_points(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in GROUND_PATCH_SEGMENTS:
		var angle: float = TAU * float(i) / float(GROUND_PATCH_SEGMENTS)
		# Нервный органичный край: смещение вершин по комбинации синусов (процедурный шум без текстур).
		var noise: float = sin(angle * 7.0 + _ground_seed) * 0.12
		noise += cos(angle * 13.0 + _ground_seed * 0.7) * 0.08
		noise += sin(angle * 3.0 + _ground_seed * 1.3) * 0.05
		var r: float = radius * (1.0 + noise)
		var point: Vector2 = Vector2.RIGHT.rotated(angle) * r
		# Привязка к пиксельной сетке даёт чёткий ступенчатый край поляны.
		point.x = snappedf(point.x, GROUND_PATCH_PIXEL_SNAP)
		point.y = snappedf(point.y, GROUND_PATCH_PIXEL_SNAP)
		points.append(point)
	return points


## Создаёт 4 декоративных столба-фонаря по углам форпоста (смещения LAMP_OFFSETS
## от Костра) с тёплым PointLight2D. Углы фиксированные: они подобраны так, чтобы
## ни один фонарь не наезжал на надписи и рамки слотов постройки (мин. зазор до
## слота — 141 px). Кладётся в родителя (как и поляна), чтобы не зависеть от костра.
func _build_base_lamps() -> void:
	var lamps_parent: Node = get_parent()
	if lamps_parent == null:
		return
	if lamps_parent.has_node(LAMPS_NODE_NAME):
		return
	var lamps: Node2D = Node2D.new()
	lamps.name = LAMPS_NODE_NAME
	lamps.z_index = LAMP_Z_INDEX
	var light_texture: GradientTexture2D = _make_lamp_light_texture()
	for offset in LAMP_OFFSETS:
		lamps.add_child(_make_lamp_post(offset, light_texture))
	lamps.position = position
	# Родитель в _ready ещё занят настройкой детей — добавляем отложенно.
	lamps_parent.add_child.call_deferred(lamps)


## Пакет 6: отложенная (call_deferred из _ready) круговая планировка базы.
## 1) Выравнивает существующие узлы Main.tscn по кольцам обороны (BASE_LAYOUT);
## 2) планирует 3 доп. слота (EXTRA_SLOT_SPECS) — уже от НОВЫХ позиций, поэтому
##    страховочный зазор считается от выровненной раскладки;
## 3) создаёт эти слоты в родителе Костра (Main).
func _apply_base_layout() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null or not is_instance_valid(parent_node) or not (parent_node is Node2D):
		return
	_align_scene_nodes(parent_node)
	_plan_extra_build_slots()
	_create_extra_build_slots()


## Ставит существующие узлы базы (склад, палатка рабочего, мастерская, турели,
## ловушка, баррикада) на смещения BASE_LAYOUT от Костра. Отсутствующие в сцене
## узлы молча пропускаются (.tscn не меняется — двигаем только то, что есть).
func _align_scene_nodes(parent_node: Node) -> void:
	for entry in BASE_LAYOUT:
		var node_name: String = String(entry["node"])
		var offset: Vector2 = entry["offset"]
		var node: Node = parent_node.get_node_or_null(node_name)
		if node == null or not (node is Node2D):
			continue
		(node as Node2D).global_position = global_position + offset


## Ставит уже существующие в родителе (Main.tscn) узлы базы на симметричные
## позиции EXISTING_BASE_NODES_LAYOUT относительно global_position Костра:
## Storage, BuildWorker, BuildWorkshop, BuildMachineGun, BuildFlamethrower,
## BuildTrap, BuildBarricade. Отсутствующие узлы молча пропускаются.
## Вызывается отложенно (call_deferred) из _ready, чтобы не менять позиции
## соседей во время настройки детей родителем.
func _arrange_existing_base_nodes() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null or not is_instance_valid(parent_node) or not (parent_node is Node2D):
		return
	for entry in EXISTING_BASE_NODES_LAYOUT:
		var node_name: String = String(entry["node"])
		var offset: Vector2 = entry["offset"]
		var node: Node = parent_node.get_node_or_null(node_name)
		if node == null or not (node is Node2D):
			continue
		(node as Node2D).global_position = global_position + offset


## Пакет 5/6: планирует 3 дополнительных слота обороны по фиксированным
## смещениям EXTRA_SLOT_SPECS от Костра (восточный пулемёт, западная и северная
## баррикады). Каждая позиция дополнительно проверяется на зазор
## EXTRA_SLOT_MIN_DISTANCE от всех существующих слотов и от Костра (страховка
## от наложений, если раскладку или Main.tscn поменяют).
## Только заполняет _extra_slot_plan (без создания узлов).
func _plan_extra_build_slots() -> void:
	_extra_slot_plan.clear()
	var parent_node: Node = get_parent()
	if parent_node == null or not (parent_node is Node2D):
		return
	# Защита от повторного создания (если сцена/костёр переинициализируются).
	if parent_node.has_node(EXTRA_TURRET_NODE_NAME):
		return
	# Уже занятые позиции: все существующие слоты постройки + центр Костра.
	var occupied: Array[Vector2] = _collect_build_zone_positions()
	occupied.append(global_position)
	for spec in EXTRA_SLOT_SPECS:
		var offset: Vector2 = spec["offset"]
		var global_pos: Vector2 = global_position + offset
		if not _is_extra_slot_position_free(global_pos, occupied):
			continue
		occupied.append(global_pos)
		_extra_slot_plan.append({
			"global_pos": global_pos,
			"kind": String(spec["kind"]),
			"index": int(spec["index"]),
		})


## Отложенная (call_deferred) часть: создаёт узлы BuildZone по плану, построенному
## в _ready. Отложенно — потому что в _ready родитель ещё занят настройкой детей.
func _create_extra_build_slots() -> void:
	if _extra_slot_plan.is_empty():
		return
	var parent_node: Node = get_parent()
	if parent_node == null or not is_instance_valid(parent_node) or not (parent_node is Node2D):
		_extra_slot_plan.clear()
		return
	if parent_node.has_node(EXTRA_TURRET_NODE_NAME):
		_extra_slot_plan.clear()
		return
	var parent_2d: Node2D = parent_node as Node2D
	var barricade_scene: PackedScene = load(BARRICADE_SCENE_PATH) as PackedScene
	var turret_scene: PackedScene = load(EXTRA_TURRET_SCENE_PATH) as PackedScene
	for entry in _extra_slot_plan:
		var global_pos: Vector2 = entry["global_pos"]
		var kind: String = String(entry["kind"])
		if kind == "turret" or kind == "machine_gun":
			BuildZone.create_extra_slot(parent_2d, parent_2d.to_local(global_pos), EXTRA_TURRET_BUILDING, EXTRA_TURRET_WOOD_COST, EXTRA_TURRET_SCRAP_COST, turret_scene, EXTRA_TURRET_NODE_NAME)
		else:
			var slot_name: String = "BuildBarricadeExtra%d" % int(entry["index"])
			BuildZone.create_extra_slot(parent_2d, parent_2d.to_local(global_pos), EXTRA_BARRICADE_BUILDING, EXTRA_BARRICADE_WOOD_COST, EXTRA_BARRICADE_SCRAP_COST, barricade_scene, slot_name)
	_extra_slot_plan.clear()


## true, если позиция слота не перекрывает уже занятые точки (зазор >= EXTRA_SLOT_MIN_DISTANCE).
func _is_extra_slot_position_free(world_pos: Vector2, occupied: Array[Vector2]) -> bool:
	for point in occupied:
		if world_pos.distance_to(point) < EXTRA_SLOT_MIN_DISTANCE:
			return false
	return true


## Собирает мировые позиции всех зон постройки (BuildZone): и как соседей по
## родителю (зона могла ещё не успеть добавиться в группу в своём _ready),
## и из группы "build_zone" (на случай, если зоны лежат в другом контейнере).
func _collect_build_zone_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var parent_node: Node = get_parent()
	if parent_node != null:
		for child in parent_node.get_children():
			if child is BuildZone and child is Node2D:
				positions.append((child as Node2D).global_position)
	# Пакет 5: ещё не созданные (отложенные) доп. слоты тоже учитываются,
	# чтобы проверка зазоров видела весь план целиком.
	for entry in _extra_slot_plan:
		var planned_pos: Vector2 = entry["global_pos"]
		if not positions.has(planned_pos):
			positions.append(planned_pos)
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group(BUILD_ZONE_GROUP):
			if node is Node2D:
				var pos: Vector2 = (node as Node2D).global_position
				if not positions.has(pos):
					positions.append(pos)
	return positions


## Один столб-фонарь: тень, основание, столб, корпус с тёплой линзой и PointLight2D.
## local_offset — смещение столба относительно Костра (в координатах узла BaseLamps,
## который сам позиционируется в точку Костра).
func _make_lamp_post(local_offset: Vector2, light_texture: Texture2D) -> Node2D:
	var post: Node2D = Node2D.new()
	post.name = "BaseLamp"
	post.position = local_offset
	post.add_child(_make_lamp_rect("Shadow", Vector2(-7.0, -2.0), Vector2(14.0, 4.0), LAMP_SHADOW_COLOR))
	post.add_child(_make_lamp_rect("Base", Vector2(-4.0, -3.0), Vector2(8.0, 4.0), LAMP_POST_BASE_COLOR))
	post.add_child(_make_lamp_rect(
		"Pole", Vector2(-LAMP_POST_WIDTH * 0.5, -LAMP_POST_HEIGHT),
		Vector2(LAMP_POST_WIDTH, LAMP_POST_HEIGHT), LAMP_POST_COLOR))
	# Корпус фонаря расположен на верхушке столба.
	var lantern_y: float = -LAMP_POST_HEIGHT - 10.0
	post.add_child(_make_lamp_rect("Frame", Vector2(-5.0, lantern_y), Vector2(10.0, 10.0), LAMP_FRAME_COLOR))
	post.add_child(_make_lamp_rect(
		"Lantern", Vector2(-3.0, lantern_y + 2.0), Vector2(LAMP_LANTERN_SIZE, LAMP_LANTERN_SIZE), LAMP_LANTERN_COLOR))
	post.add_child(_make_lamp_rect("LanternCore", Vector2(-1.0, lantern_y + 4.0), Vector2(2.0, 2.0), LAMP_LANTERN_CORE_COLOR))
	post.add_child(_make_lamp_rect("Cap", Vector2(-6.0, lantern_y - 3.0), Vector2(12.0, 3.0), LAMP_FRAME_COLOR))
	var light: PointLight2D = PointLight2D.new()
	light.name = "Light"
	light.texture = light_texture
	light.color = LAMP_LIGHT_COLOR
	light.energy = LAMP_LIGHT_ENERGY
	light.texture_scale = LAMP_LIGHT_TEXTURE_SCALE
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.position = Vector2(0.0, lantern_y + 5.0)
	post.add_child(light)
	return post


## Пиксельный прямоугольник фонаря (ColorRect, не перехватывает мышь).
func _make_lamp_rect(node_name: String, rect_position: Vector2, rect_size: Vector2, color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.name = node_name
	rect.position = rect_position
	rect.size = rect_size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Радиальная текстура света фонаря (белый градиент с alpha = 0 на краю).
func _make_lamp_light_texture() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = _make_alpha_gradient(LAMP_LIGHT_GRADIENT_STOPS)
	texture.width = LAMP_LIGHT_TEXTURE_SIZE
	texture.height = LAMP_LIGHT_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Применяет урон. Значения <= 0 и повторный урон после разрушения игнорируются.
## Мета-улучшение «Укрепление Костра» (campfire_damage_reduction, −8% за уровень,
## до −40% на 5 уровнях) снижает входящий урон, но не менее 1 единицы.
func take_damage(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	var reduction: float = clampf(float(GameManager.get_modifier("campfire_damage_reduction", 0.0)), 0.0, 0.9)
	var final_amount: int = amount
	if reduction > 0.0:
		final_amount = maxi(1, roundi(float(amount) * (1.0 - reduction)))
	current_hp = maxi(current_hp - final_amount, 0)
	_play_hit_feedback()
	_refresh_hp_bar()
	hp_changed.emit(current_hp, max_hp)
	damaged.emit(final_amount)
	# Учёт для бонуса «Идеальная оборона»: ночь с уроном по Костру бонус не даёт.
	DayNightManager.notify_campfire_damaged()
	_try_trigger_shockwave()
	if current_hp <= 0:
		_destroy()


# --- «Шоковая волна» (карточка campfire_shockwave) --------------------------

## При получении урона (если взята карточка и перезарядка прошла) испускает
## ударную волну радиусом SHOCKWAVE_RADIUS, отбрасывающую зомби назад.
func _try_trigger_shockwave() -> void:
	if not bool(GameManager.get_modifier("campfire_shockwave", false)):
		return
	if _shockwave_cooldown_left > 0.0:
		return
	_shockwave_cooldown_left = SHOCKWAVE_COOLDOWN
	SoundManager.play("shockwave", SHOCKWAVE_SOUND_DB, 0.04)
	_play_shockwave_visual()
	if not is_inside_tree():
		return
	var radius_sq: float = SHOCKWAVE_RADIUS * SHOCKWAVE_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not (node is Node2D):
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		if global_position.distance_squared_to(enemy.global_position) > radius_sq:
			continue
		if enemy.has_method("receive_shockwave"):
			enemy.receive_shockwave(global_position, SHOCKWAVE_KNOCKBACK_DISTANCE)


## Расширяющееся и гаснущее кольцо ударной волны (Line2D + Tween, без шейдеров).
func _play_shockwave_visual() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var wave_node: Node2D = Node2D.new()
	wave_node.name = "CampfireShockwave"
	var points: PackedVector2Array = PackedVector2Array()
	for i in SHOCKWAVE_SEGMENTS:
		var angle: float = TAU * float(i) / float(SHOCKWAVE_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * SHOCKWAVE_RADIUS)
	var ring: Line2D = Line2D.new()
	ring.points = points
	ring.closed = true
	ring.width = SHOCKWAVE_RING_WIDTH
	ring.default_color = SHOCKWAVE_COLOR
	ring.joint_mode = Line2D.LINE_JOINT_ROUND
	ring.antialiased = true
	wave_node.add_child(ring)
	get_parent().add_child(wave_node)
	wave_node.global_position = global_position
	wave_node.scale = Vector2.ONE * 0.25
	var tween: Tween = wave_node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(wave_node, "scale", Vector2.ONE, SHOCKWAVE_FADE_TIME)
	tween.tween_property(wave_node, "modulate:a", 0.0, SHOCKWAVE_FADE_TIME)
	tween.finished.connect(wave_node.queue_free)


## Восстанавливает прочность (например, Мастерская / апгрейды). Не выше max_hp.
func heal(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return
	if current_hp >= max_hp:
		return
	current_hp = mini(current_hp + amount, max_hp)
	_refresh_hp_bar()
	hp_changed.emit(current_hp, max_hp)


## Текущее HP (для HUD / внешних систем).
func get_hp() -> int:
	return current_hp


## Максимальное HP.
func get_max_hp() -> int:
	return max_hp


## Доля здоровья от максимума (0.0..1.0) для прогресс-бара.
func get_hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(current_hp) / float(max_hp)


func is_destroyed() -> bool:
	return _is_destroyed


## Воскрешение после разрушения (второй шанс за рекламу). ratio: доля max_hp (0.0..1.0).
func revive(ratio: float) -> void:
	_is_destroyed = false
	current_hp = maxi(roundi(float(max_hp) * clampf(ratio, 0.0, 1.0)), 1)
	modulate = Color.WHITE
	_refresh_hp_bar()
	# После воскрешения сразу возвращаем ореолу света штатный радиус (с учётом
	# активного «Форсажа»/тумана), не дожидаясь следующего _process.
	_update_halo_scale()
	hp_changed.emit(current_hp, max_hp)


## Ярко-белая вспышка (0.08 с) и лёгкая тряска визуала при ударе (Tween, без шейдеров).
func _play_hit_feedback() -> void:
	if not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	modulate = HIT_FLASH_COLOR
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "modulate", Color.WHITE, HIT_FLASH_TIME)
	# Трясём только визуал: позицию StaticBody2D не трогаем (коллизия фиксирована).
	if _visual != null:
		_visual.position = _base_visual_position
		_hit_tween.parallel().tween_property(
			_visual, "position", _base_visual_position + Vector2(SHAKE_OFFSET, 0.0), SHAKE_STEP_TIME
		)
		_hit_tween.tween_property(
			_visual, "position", _base_visual_position - Vector2(SHAKE_OFFSET, 0.0), SHAKE_STEP_TIME
		)
		_hit_tween.tween_property(_visual, "position", _base_visual_position, SHAKE_STEP_TIME)


func _destroy() -> void:
	_is_destroyed = true
	_end_fuel_boost()
	_refresh_hp_bar()
	campfire_destroyed.emit()
	if not is_inside_tree():
		return
	# Гасим вспышку урона, чтобы её Tween не спорил с затемнением разрушения.
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	if _sparks != null and is_instance_valid(_sparks):
		_sparks.emitting = false
	# Мягкое затемнение как фидбек разрушения.
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", DESTROY_FADE_COLOR, DESTROY_FADE_TIME)


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)


# --- Полоска HP над костром -------------------------------------------------

## Создаёт компактную оранжево-красную полоску HP прямо над костром
## (рамка, тёмный фон и заливка). Видна только при HP ниже максимума.
func _build_hp_bar() -> void:
	if _hp_bar != null:
		return
	_hp_bar = Node2D.new()
	_hp_bar.name = "HpBar"
	_hp_bar.position = Vector2(0.0, HP_BAR_OFFSET_Y)
	_hp_bar.z_index = 6
	var origin: Vector2 = Vector2(-HP_BAR_WIDTH * 0.5, -HP_BAR_HEIGHT * 0.5)
	var border: ColorRect = ColorRect.new()
	border.name = "Border"
	border.color = HP_BAR_BORDER_COLOR
	border.position = origin - Vector2(1.0, 1.0)
	border.size = Vector2(HP_BAR_WIDTH + 2.0, HP_BAR_HEIGHT + 2.0)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_child(border)
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
	background.color = HP_BAR_BG_COLOR
	background.position = origin
	background.size = Vector2(HP_BAR_WIDTH, HP_BAR_HEIGHT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_child(background)
	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.name = "Fill"
	_hp_bar_fill.color = HP_BAR_FULL_COLOR
	_hp_bar_fill.position = origin
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH, HP_BAR_HEIGHT)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_child(_hp_bar_fill)
	_hp_bar.visible = false
	add_child(_hp_bar)
	_refresh_hp_bar()


## Пересчитывает ширину и цвет заливки по текущему HP (оранжевый -> красный).
func _refresh_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = get_hp_ratio()
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH * ratio, HP_BAR_HEIGHT)
	_hp_bar_fill.color = HP_BAR_EMPTY_COLOR.lerp(HP_BAR_FULL_COLOR, ratio)
	if _hp_bar != null:
		_hp_bar.visible = current_hp < max_hp and not _is_destroyed


# --- Полоска «Форсажа» под костром -------------------------------------------

## Создаёт тонкую оранжево-золотую полоску (44x4 px) под костром (скрыта по умолчанию).
func _build_fuel_bar() -> void:
	if _fuel_bar != null:
		return
	_fuel_bar = Node2D.new()
	_fuel_bar.name = "FuelBoostBar"
	_fuel_bar.position = Vector2(0.0, FUEL_BAR_OFFSET_Y)
	_fuel_bar.z_index = FUEL_BAR_Z_INDEX
	_fuel_bar.visible = false
	var origin: Vector2 = Vector2(-FUEL_BAR_WIDTH * 0.5, -FUEL_BAR_HEIGHT * 0.5)
	var border: ColorRect = ColorRect.new()
	border.name = "Border"
	border.color = FUEL_BAR_BORDER_COLOR
	border.position = origin - Vector2(1.0, 1.0)
	border.size = Vector2(FUEL_BAR_WIDTH + 2.0, FUEL_BAR_HEIGHT + 2.0)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_child(border)
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
	background.color = FUEL_BAR_BG_COLOR
	background.position = origin
	background.size = Vector2(FUEL_BAR_WIDTH, FUEL_BAR_HEIGHT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_child(background)
	_fuel_bar_fill = ColorRect.new()
	_fuel_bar_fill.name = "Fill"
	_fuel_bar_fill.color = FUEL_BAR_FILL_COLOR
	_fuel_bar_fill.position = origin
	_fuel_bar_fill.size = Vector2(0.0, FUEL_BAR_HEIGHT)
	_fuel_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_bar.add_child(_fuel_bar_fill)
	add_child(_fuel_bar)


## Полоска видна только во время активного форсажа; заливка плавно тает
## пропорционально остатку _fuel_boost_left / FUEL_BOOST_DURATION (за 6.0 с).
func _refresh_fuel_bar() -> void:
	if _fuel_bar == null:
		return
	var active: bool = _fuel_boost_left > 0.0 and not _is_destroyed
	_fuel_bar.visible = active
	if _fuel_bar_fill == null:
		return
	var ratio: float = clampf(_fuel_boost_left / maxf(FUEL_BOOST_DURATION, 0.001), 0.0, 1.0)
	_fuel_bar_fill.size = Vector2(FUEL_BAR_WIDTH * ratio, FUEL_BAR_HEIGHT)


# --- «Форсаж Костра» --------------------------------------------------------

## Можно ли применить «Форсаж Костра»: костёр жив и на складе >= 15 дерева.
func can_apply_fuel_boost() -> bool:
	if _is_destroyed:
		return false
	return GameManager.wood >= FUEL_COST_WOOD


## true, пока действует «Форсаж Костра» (расширенный свет + поджог зомби).
func is_fuel_boost_active() -> bool:
	return _fuel_boost_left > 0.0


## Клавиша «Форсаж Костра»: E в английской раскладке или У в русской (ЦФЫВ).
## В Godot 4 нет констант KEY_CYRILLIC_*: keycode/unicode печатной клавиши равны
## Unicode-коду символа, поэтому У задаём числовыми кодами (верхний и нижний регистр).
## Дополнительно проверяем physical_keycode (KEY_E), чтобы работало в Web-сборке.
const RU_KEY_U_UPPER: int = 0x423
const RU_KEY_U_LOWER: int = 0x443

static func is_fuel_key_event(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event: InputEventKey = event as InputEventKey
	var code: int = int(key_event.keycode)
	var physical: int = int(key_event.physical_keycode)
	var unicode: int = int(key_event.unicode)
	return (code == int(KEY_E) or physical == int(KEY_E)
		or code == RU_KEY_U_UPPER or code == RU_KEY_U_LOWER
		or unicode == RU_KEY_U_UPPER or unicode == RU_KEY_U_LOWER)


## «Форсаж Костра»: тратит 15 дерева, лечит костёр на +50 HP, на 6 сек
## расширяет радиус света в 1.5 раза и поджигает ближайших зомби.
## Возвращает true, если действие состоялось.
func apply_fuel_boost() -> bool:
	if not can_apply_fuel_boost():
		return false
	if not GameManager.spend_resources(FUEL_COST_WOOD, 0):
		return false
	heal(FUEL_HEAL_AMOUNT)
	_start_fuel_boost()
	return true


func _start_fuel_boost() -> void:
	_fuel_boost_left = FUEL_BOOST_DURATION
	if _fuel_burn_timer != null and _fuel_burn_timer.is_stopped():
		_fuel_burn_timer.start()
	_update_halo_scale()
	_refresh_fuel_bar()
	_burn_nearby_zombies()


func _end_fuel_boost() -> void:
	_fuel_boost_left = 0.0
	if _fuel_burn_timer != null and not _fuel_burn_timer.is_stopped():
		_fuel_burn_timer.stop()
	_update_halo_scale()
	_refresh_fuel_bar()


## Итоговый масштаб ореола света: ×1.5 на время «Форсажа», ×0.7 в «Густой туман»
## (ночной модификатор). Применяется только при изменении, чтобы не дёргать свет.
func _update_halo_scale() -> void:
	if _halo == null or not is_instance_valid(_halo):
		return
	var scale_factor: float = 1.0
	if _fuel_boost_left > 0.0:
		scale_factor *= FUEL_LIGHT_MULTIPLIER
	if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_FOG):
		scale_factor *= FOG_LIGHT_MULTIPLIER
	var desired: float = HALO_TEXTURE_SCALE * scale_factor
	if is_equal_approx(desired, _halo_scale_applied):
		return
	_halo_scale_applied = desired
	_halo.texture_scale = desired


func _setup_fuel_burn_timer() -> Timer:
	var timer: Timer = get_node_or_null("FuelBurnTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "FuelBurnTimer"
		add_child(timer)
	timer.wait_time = FUEL_BURN_TICK
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_fuel_burn_tick):
		timer.timeout.connect(_on_fuel_burn_tick)
	return timer


func _on_fuel_burn_tick() -> void:
	if _fuel_boost_left <= 0.0 or _is_destroyed:
		_end_fuel_boost()
		return
	_burn_nearby_zombies()


## Поджигает зомби в радиусе FUEL_BURN_RADIUS: каждый тик наносит FUEL_BURN_DAMAGE.
func _burn_nearby_zombies() -> void:
	if not is_inside_tree():
		return
	var radius_sq: float = FUEL_BURN_RADIUS * FUEL_BURN_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if not (node is Node2D):
			continue
		var enemy: Node2D = node as Node2D
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		if global_position.distance_squared_to(enemy.global_position) > radius_sq:
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(FUEL_BURN_DAMAGE)
