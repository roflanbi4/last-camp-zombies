class_name Zombie
extends CharacterBody2D
## Зомби: идёт к костру, ломает баррикады на пути и бьёт цель по таймеру.
##
## Физический слой: 4 (Enemies) => бит 8; маска: 1 (World) => бит 1 — задаются в коде.
## Группа: "enemies" (по ней ищут цели турели и ловушки).
## Тип задаётся через configure() (или @export zombie_type); от типа зависят
## max_hp / speed / damage, которые масштабируются номером ночи (волной).

## Слой 4 = Enemies => битовое значение 8.
const ENEMIES_LAYER_BIT: int = 8
## Маска: слой 1 = World => битовое значение 1.
const WORLD_LAYER_BIT: int = 1
const ENEMIES_GROUP: String = "enemies"
const CAMPFIRE_GROUP: String = "campfire"
const BARRICADE_GROUP: String = "barricade"
const PLAYER_GROUP: String = "player"

## Рост HP и урона за каждую ночь: множитель = 1.0 + (wave - 1) * NIGHT_HP_FACTOR.
## Баланс (Пакет 4): рост HP за волну усилен на +12% (0.22 -> 0.2464), чтобы
## прокачка обороны имела смысл на поздних волнах.
const NIGHT_HP_FACTOR: float = 0.2464
const NIGHT_DAMAGE_FACTOR: float = 0.22
## Скорость растёт заметно медленнее, иначе поздние волны станут нечестными.
const NIGHT_SPEED_FACTOR: float = 0.06

## Базовые характеристики по типу: [max_hp, speed, damage, attack_range].
## attack_range — дистанция, с которой зомби бьёт (у spitter дальний бой).
const STATS: Dictionary = {
	"walker": [30.0, 45.0, 10.0, 22.0],
	"runner": [20.0, 90.0, 8.0, 22.0],
	"spitter": [25.0, 45.0, 7.0, 180.0],
	"brute": [180.0, 32.0, 40.0, 26.0],
	# Золотой носильщик: быстрый, не атакует, живёт GOLDEN_ESCAPE_TIME сек.
	"golden": [55.0, 125.0, 0.0, 0.0],
	# Некромант: с 10-й ночи заменяет Громилу, призывает раннеров.
	"necromancer": [220.0, 30.0, 25.0, 26.0],
	# Зомби-горожанка (zombie_girl.png): быстрая и ловкая, со 2-й волны.
	"girl": [22.0, 102.0, 8.0, 22.0],
	# Зомби-оборотень (zombie_werewolf.png): крепкий агрессивный боец с рывком вблизи, с 4-й волны.
	"werewolf": [70.0, 72.0, 16.0, 24.0],
}

## Визуальный масштаб по типу: масштабирует спрайт и радиус коллизии зомби.
const TYPE_SCALE: Dictionary = {
	"walker": 1.0,
	"runner": 0.85,
	"spitter": 1.0,
	"brute": 1.65,
	"golden": 0.9,
	"necromancer": 1.4,
	"girl": 0.85,
	"werewolf": 1.15,
}
## Оттенок спрайта по типу: runner — оранжевый, spitter — ядовито-зелёный, brute — тёмно-красный,
## golden — золотой, necromancer — белый (спрайт уже цветной); girl/werewolf — свои цветные
## спрайты, поэтому оттенок почти белый (лёгкая цветокоррекция без искажения палитры).
const TYPE_TINT: Dictionary = {
	"walker": Color(0.45, 0.7, 0.4, 1.0),
	"runner": Color(1.0, 0.6, 0.25, 1.0),
	"spitter": Color(0.45, 1.0, 0.35, 1.0),
	"brute": Color(0.65, 0.2, 0.2, 1.0),
	"golden": Color(2.2, 1.75, 0.25, 1.0),
	"necromancer": Color(1.0, 1.0, 1.0, 1.0),
	"girl": Color(1.0, 0.94, 0.94, 1.0),
	"werewolf": Color(0.96, 0.96, 1.0, 1.0),
}
const DEFAULT_TINT: Color = Color(0.45, 0.7, 0.4, 1.0)

## Охранник дневного ящика: агрится, когда игрок ближе GUARD_AGGRO_RADIUS к посту,
## и возвращается на пост, если игрок дальше GUARD_LEASH_RADIUS или мёртв.
const GUARD_AGGRO_RADIUS: float = 180.0
const GUARD_LEASH_RADIUS: float = 280.0
## Порог «вернулся на пост», px.
const GUARD_ARRIVE_EPSILON: float = 4.0

## Интервал атаки, сек.
const ATTACK_INTERVAL: float = 1.0
## Допуск к дистанции атаки, px (чтобы не «залипать» на границе).
const ATTACK_REACH_MARGIN: float = 6.0
## Радиус коллизии самого зомби (CircleShape2D radius=10 в Zombie.tscn).
## Нужен, чтобы досягаемость цели учитывала физический контакт: например,
## до костра (радиус 22) центры могут сблизиться только на 10 + 22 = 32 px.
const ZOMBIE_RADIUS: float = 10.0
## Шанс и количество шестерёнок за убийство (brute — всегда и много).
## Шестерёнки выпадают на землю физическим GearPickup (магнит + автосбор в DAY).
const GEAR_CHANCE: float = 0.2
const GEAR_AMOUNT_NORMAL: int = 1
const GEAR_AMOUNT_BRUTE: int = 15
## «Густой туман» (ночной модификатор): множитель шестерёнок с зомби.
const FOG_GEAR_MULTIPLIER: int = 2

## Золотой носильщик (golden): несётся через карту мимо лагеря, не атакует Костёр
## и через GOLDEN_ESCAPE_TIME сек исчезает. За убийство — GOLDEN_GEARS шестерёнок
## (всегда) и ресурсный ящик LootCrate на месте гибели.
const GOLDEN_ESCAPE_TIME: float = 10.0
const GOLDEN_GEARS: int = 8
## Разброс направления рывка относительно линии на Костёр, рад (±0.3 ≈ ±17°).
const GOLDEN_DIRECTION_SPREAD: float = 0.3
const GOLDEN_LOOT_CRATE_PATH: String = "res://scenes/LootCrate.tscn"
const GOLDEN_CRATE_OFFSET: Vector2 = Vector2(0.0, 4.0)
const GOLDEN_ESCAPE_TEXT: String = "Ускользнул!"
const GOLDEN_ESCAPE_TEXT_COLOR: Color = Color(1.0, 0.84, 0.22)
const GOLDEN_LOOT_TEXT: String = "ЗОЛОТОЙ! +%d ⚙"
const GOLDEN_LOOT_TEXT_COLOR: Color = Color(1.0, 0.88, 0.30)

## Некромант (necromancer): раз в NECROMANCER_SUMMON_INTERVAL сек призывает
## NECROMANCER_SUMMON_COUNT раннеров рядом с собой (через WaveSpawner.spawn_summon).
const WAVE_SPAWNER_GROUP: String = "wave_spawner"
const NECROMANCER_SUMMON_INTERVAL: float = 6.0
const NECROMANCER_SUMMON_COUNT: int = 2
const NECROMANCER_SUMMON_TYPE: String = "runner"
const NECROMANCER_SUMMON_RADIUS: float = 40.0
const NECROMANCER_SUMMON_TEXT: String = "Призыв!"
const NECROMANCER_SUMMON_TEXT_COLOR: Color = Color(0.80, 0.55, 1.0)
## Лимит живых врагов в группе "enemies": при >= NECROMANCER_MAX_ENEMIES Некромант не призывает.
const NECROMANCER_MAX_ENEMIES: int = 25
## Уникальный спрайт Некроманта (32x32): тёмный балахон, фиолетовый посох и глаза.
const NECROMANCER_SPRITE_PATH: String = "res://assets/sprites/zombie_necromancer.png"
## Уникальные спрайты новых типов (Пакет 4, 24x24): горожанка в рваном красном
## платье и оборотень в рваных джинсах с волчьими ушами, когтями и жёлтыми глазами.
const GIRL_SPRITE_PATH: String = "res://assets/sprites/zombie_girl.png"
const WEREWOLF_SPRITE_PATH: String = "res://assets/sprites/zombie_werewolf.png"
## Типы со своим цветным спрайтом (глаза уже нарисованы на спрайте — красные
## программные точки глаз для них скрываются).
const CUSTOM_SPRITE_TYPES: Array[String] = ["necromancer", "girl", "werewolf"]

## Оборотень (werewolf): рывок вблизи цели — ускорение к Костру, когда до него
## остаётся <= WEREWOLF_LUNGE_RANGE, но ещё не в контакте (> WEREWOLF_LUNGE_MIN_RANGE).
## Перезарядка рывка WEREWOLF_LUNGE_COOLDOWN сек, длительность WEREWOLF_LUNGE_DURATION сек.
const WEREWOLF_LUNGE_RANGE: float = 110.0
const WEREWOLF_LUNGE_MIN_RANGE: float = 42.0
const WEREWOLF_LUNGE_COOLDOWN: float = 3.0
const WEREWOLF_LUNGE_DURATION: float = 0.35
const WEREWOLF_LUNGE_SPEED_MULTIPLIER: float = 2.4

## Рычание зомби (SoundManager: «zombie_groan»), позиционно через play_at.
## Общий (статический) кулдаун GROAN_SHARED_COOLDOWN_MSEC (2.5 с) на всех зомби,
## чтобы спавн/атака волны не превращались в звуковой спам.
const GROAN_SOUND_NAME: String = "zombie_groan"
const GROAN_SOUND_DB: float = -12.0
const GROAN_PITCH_VARIATION: float = 0.2
const GROAN_SHARED_COOLDOWN_MSEC: int = 2500
## Время (мс, Time.get_ticks_msec()) последнего проигранного рычания — общий кулдаун.
static var _last_groan_msec: int = -1000000

## Золотой носильщик: пульсирующее золотое свечение вокруг (PointLight2D, радиус ~45 px).
const GOLDEN_LIGHT_COLOR: Color = Color(1.0, 0.85, 0.2, 1.0)
const GOLDEN_LIGHT_ENERGY: float = 1.6
const GOLDEN_LIGHT_ENERGY_PULSE: float = 0.7
const GOLDEN_LIGHT_PULSE_SPEED: float = 7.0
const GOLDEN_LIGHT_TEXTURE_SIZE: int = 64
## Масштаб текстуры света: радиус = 64 * 1.4 / 2 ≈ 45 px.
const GOLDEN_LIGHT_TEXTURE_SCALE: float = 1.4
const GOLDEN_LIGHT_GRADIENT_STOPS: Array = [
	[0.0, 1.0],
	[0.35, 0.72],
	[0.65, 0.34],
	[0.85, 0.12],
	[1.0, 0.0],
]

## «Зажигательные патроны»: горение 3 сек, 5 урона раз в секунду, оранжевый оттенок.
const BURN_DURATION_TICKS: float = 3.0
const BURN_TICK_INTERVAL: float = 1.0
const BURN_TICK_DAMAGE: int = 5
const BURN_TINT: Color = Color(1.0, 0.55, 0.15, 1.0)
const BURN_TINT_WEIGHT: float = 0.55

## «Кровавая луна» (ночной модификатор): зомби +20% скорости и взрыв при смерти.
const BLOOD_MOON_SPEED_MULTIPLIER: float = 1.2
const BLOOD_MOON_EXPLOSION_RADIUS: float = 64.0
const BLOOD_MOON_EXPLOSION_DAMAGE: int = 20
const BLOOD_MOON_EXPLOSION_FADE_TIME: float = 0.25
const BLOOD_MOON_EXPLOSION_COLOR: Color = Color(0.9, 0.15, 0.1, 0.5)
const BLOOD_MOON_EXPLOSION_SEGMENTS: int = 20

## Параметры визуального отклика на урон: короткая белая вспышка с возвратом
## к прежнему modulate (оттенок типа живёт на спрайте и не затрагивается).
const HIT_FLASH_COLOR: Color = Color(2.2, 2.2, 2.2)
const HIT_FLASH_TIME: float = 0.08
## Процедурная анимация ходьбы: амплитуда покачивания спрайта (рад) и скорость фазы.
const WALK_SWAY_AMPLITUDE: float = 0.14
const WALK_SWAY_SPEED: float = 9.0
## Выпад при ударе: смещение спрайта вперёд (px) и тайминги Tween, сек.
const ATTACK_LUNGE_DISTANCE: float = 6.0
const ATTACK_LUNGE_TIME: float = 0.09
const ATTACK_LUNGE_BACK_TIME: float = 0.16
## Кислотный сгусток spitter: время полёта (Tween), радиус и цвет Polygon2D.
const ACID_SHOT_TIME: float = 0.2
const ACID_SHOT_RADIUS: float = 5.0
const ACID_SHOT_SEGMENTS: int = 10
const ACID_SHOT_COLOR: Color = Color(0.45, 1.0, 0.3, 0.95)
const ACID_SHOT_Z_INDEX: int = 12
const ACID_SHOT_OFFSET: Vector2 = Vector2(0.0, -6.0)
## Крошечный след гибели зомби на земле: тёмное пиксельное пятно с косточкой,
## z = -44 (над поляной и обгоревшими пятнами), плавно гаснет за 4 сек.
const DEATH_MARK_Z_INDEX: int = -44
const DEATH_MARK_FADE_TIME: float = 4.0
const DEATH_MARK_OFFSET: Vector2 = Vector2(0.0, 6.0)
const DEATH_MARK_SPOT_SIZE: Vector2 = Vector2(6.0, 3.0)
const DEATH_MARK_BONE_SIZE: Vector2 = Vector2(4.0, 1.0)
const DEATH_MARK_SPOT_COLOR: Color = Color(0.22, 0.05, 0.05, 0.75)
const DEATH_MARK_BONE_COLOR: Color = Color(0.86, 0.83, 0.70, 0.90)

## Звук смерти зомби (SoundManager): обычным — тихо, боссам (brute/necromancer) —
## тон чуть ниже (pitch 0.75) и на 3 дБ громче.
const DEATH_SOUND_NAME: String = "zombie_die"
const DEATH_SOUND_VOLUME_DB: float = -10.0
const DEATH_SOUND_PITCH_VARIATION: float = 0.14
const DEATH_SOUND_BOSS_VOLUME_DB: float = -7.0
const DEATH_SOUND_BOSS_PITCH: float = 0.75
const DEATH_SOUND_BOSS_TYPES: Array[String] = ["brute", "necromancer"]

## Компактная полоска HP над зомби (создаётся программно в _ready).
const HP_BAR_WIDTH: float = 24.0
const HP_BAR_HEIGHT: float = 4.0
const HP_BAR_OFFSET_Y: float = -20.0
const HP_BAR_BG_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const HP_BAR_FULL_COLOR: Color = Color(0.25, 0.9, 0.3, 1.0)
const HP_BAR_EMPTY_COLOR: Color = Color(0.9, 0.15, 0.15, 1.0)
## Всплывающий текст урона (-N) над зомби.
const DAMAGE_TEXT_COLOR: Color = Color(1.0, 0.4, 0.35)
const DAMAGE_TEXT_OFFSET_Y: float = -24.0
## Тень под основанием зомби (оврал, полупрозрачный, за визуалом; масштабируется по типу).
const SHADOW_COLOR: Color = Color(0, 0, 0, 0.35)
const SHADOW_Z_INDEX: int = -1
const SHADOW_OVAL_WIDTH: float = 24.0
const SHADOW_OVAL_HEIGHT: float = 10.0
## Крошечные светящиеся глаза (ColorRect 2x2): ярко читаются ночью на тёмном фоне.
const EYE_COLOR: Color = Color(1.8, 0.25, 0.15, 1.0)
const EYE_SIZE: Vector2 = Vector2(2.0, 2.0)
## Позиции глаз в локальных координатах зомби (по пикселям головы спрайта 32x32).
const EYE_LEFT_POSITION: Vector2 = Vector2(-3.0, -9.0)
const EYE_RIGHT_POSITION: Vector2 = Vector2(1.0, -9.0)

## Тип зомби. Значения: "walker" | "girl" | "runner" | "werewolf" | "spitter" | "brute" | "golden" | "necromancer".
@export_enum("walker", "girl", "runner", "werewolf", "spitter", "brute", "golden", "necromancer") var zombie_type: String = "walker"
## Режим охранника дневного ящика (включается set_guard_mode).
var is_guard: bool = false

var max_hp: int = 0
var current_hp: int = 0
var speed: float = 0.0
var damage: int = 0
## Дистанция, с которой зомби наносит урон (у spitter — 180 px).
var attack_range: float = 22.0

signal died
signal hp_changed(current_hp: int, max_hp: int)

var _slow_factor: float = 0.0
var _attack_target: Node2D = null
var _campfire: Node2D = null
var _player: Node2D = null
var _attack_timer: Timer = null
var _hit_tween: Tween = null
## Tween выпада при ударе и цвет modulate до вспышки урона (для возврата).
var _lunge_tween: Tween = null
var _flash_restore_color: Color = Color.WHITE
## Накопленное время шага для фазы покачивания спрайта.
var _walk_time: float = 0.0
var _is_dead: bool = false
var _wave: int = 1
var _configured: bool = false
var _hp_bar: Node2D = null
var _hp_bar_fill: ColorRect = null
## Пост охранника и флаг агрессии (гистерезис 180/280 px).
var _guard_pos: Vector2 = Vector2.ZERO
var _guard_aggro: bool = false
## Визуал: спрайт/коллизия и их базовые значения из сцены (до масштаба типа).
var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _base_sprite_scale: Vector2 = Vector2.ONE
## Базовая позиция спрайта (выпад при ударе возвращается к ней).
var _sprite_base_position: Vector2 = Vector2.ZERO
var _base_shape_radius: float = ZOMBIE_RADIUS
## Итоговый масштаб типа и радиус тела (для расчёта досягаемости атаки).
var _type_scale: float = 1.0
var _body_radius: float = ZOMBIE_RADIUS
## Тень под основанием (Polygon2D овал).
var _shadow: Polygon2D = null
## Группа глаз (Node2D с двумя ColorRect) — повторяет покачивание спрайта.
var _eyes: Node2D = null
## Базовый оттенок спрайта по типу (без оранжевого поджога).
var _base_tint: Color = DEFAULT_TINT
## Горение от «Зажигательных патронов»: остаток тиков (сек) и таймер следующего тика.
var _burn_ticks_left: float = 0.0
var _burn_tick_left: float = 0.0
## Золотой носильщик: направление рывка, флаг инициализации и остаток до побега, сек.
var _golden_dir: Vector2 = Vector2.RIGHT
var _golden_dir_ready: bool = false
var _golden_escape_left: float = 0.0
## Некромант: таймер призыва раннеров.
var _summon_timer: Timer = null
## Базовый спрайт зомби из сцены (возвращается, если у типа нет уникального спрайта).
var _base_sprite_texture: Texture2D = null
## Загруженный уникальный спрайт Некроманта (кэш, чтобы не грузить каждый раз).
var _necromancer_texture: Texture2D = null
## Кэш уникальных спрайтов новых типов (горожанка и оборотень).
var _girl_texture: Texture2D = null
var _werewolf_texture: Texture2D = null
## Рывок оборотня: остаток активного рывка, перезарядка и направление, сек/вектор.
var _lunge_time_left: float = 0.0
var _lunge_cooldown_left: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO
## Золотое свечение вокруг золотого носильщика и фаза его пульсации.
var _golden_light: PointLight2D = null
var _golden_light_time: float = 0.0


func _ready() -> void:
	# Строго фиксируем слои: сам на 4 (Enemies), сталкивается только с 1 (World).
	collision_layer = ENEMIES_LAYER_BIT
	collision_mask = WORLD_LAYER_BIT
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group(ENEMIES_GROUP)
	_capture_base_visuals()
	_build_eyes()
	_attack_timer = _setup_attack_timer()
	if not _configured:
		_wave = _read_current_wave()
	_apply_stats()
	_build_shadow()
	_build_hp_bar()
	if not hp_changed.is_connected(_on_hp_changed):
		hp_changed.connect(_on_hp_changed)
	# hp_changed шлём отложенно, чтобы слушатели успели подключиться.
	_announce_hp.call_deferred()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_update_burn(delta)
	if _is_dead:
		return
	# Золотой носильщик бежит через карту мимо лагеря и никого не атакует.
	if zombie_type == "golden":
		_process_golden(delta)
		_update_walk_sway(delta)
		return
	if is_guard:
		_process_guard()
		_update_walk_sway(delta)
		return
	var target: Node2D = _pick_target()
	if target != null:
		velocity = Vector2.ZERO
		_begin_attack(target)
	else:
		_end_attack()
		_move_towards_goal()
	_update_werewolf_lunge(delta)
	move_and_slide()
	_scan_for_barricade()
	_update_walk_sway(delta)


## Настраивает тип и волну ДО добавления в дерево (вызывает WaveSpawner).
func configure(type: String, wave: int) -> void:
	zombie_type = type
	_wave = maxi(wave, 1)
	_configured = true
	# Если узел уже в дереве (ручной спавн) — сразу пересчитываем характеристики.
	if is_inside_tree():
		_apply_stats()


## Включает режим охранника дневного ящика: пока игрок дальше GUARD_AGGRO_RADIUS
## от поста guard_pos — стоит на месте; подошёл ближе (и жив) — преследует и
## атакует; отбежал дальше GUARD_LEASH_RADIUS или умер — возвращается на пост.
func set_guard_mode(guard_pos: Vector2) -> void:
	is_guard = true
	_guard_pos = guard_pos
	_guard_aggro = false
	velocity = Vector2.ZERO


# --- Урон / смерть ----------------------------------------------------------

## Применяет урон. Значения <= 0 и повторный урон после смерти игнорируются.
func take_damage(amount: int) -> void:
	if _is_dead or amount <= 0:
		return
	current_hp = maxi(current_hp - amount, 0)
	# Полоска HP появляется только при получении урона и обновляется здесь же.
	if _hp_bar != null:
		_hp_bar.visible = true
	_refresh_hp_bar()
	_play_hit_feedback()
	# Всплывающий «-N» над зомби (спавним в родителя, чтобы текст пережил queue_free).
	FloatingText.spawn(get_parent(), global_position + Vector2(0.0, DAMAGE_TEXT_OFFSET_Y), "-%d" % amount, DAMAGE_TEXT_COLOR)
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0:
		_die()


## Единственная точка входа для мгновенного убийства (ручной вызов / отладка).
func kill() -> void:
	take_damage(current_hp)


## Замедление на долю factor (0.4 = -40% скорости). 0.0 — снять замедление.
func set_slow(factor: float) -> void:
	_slow_factor = clampf(factor, 0.0, 0.95)


## «Зажигательные патроны»: поджигает зомби — 5 урона раз в секунду в течение
## 3 секунд, спрайт слегка окрашивается в оранжевый. Повторное попадание
## обновляет длительность горения.
func ignite() -> void:
	if _is_dead:
		return
	if _burn_ticks_left <= 0.0:
		_burn_tick_left = BURN_TICK_INTERVAL
	_burn_ticks_left = BURN_DURATION_TICKS
	_refresh_burn_tint()


## Отбрасывает зомби от точки source_pos (шоковая волна Костра, 160 px).
func receive_shockwave(source_pos: Vector2, distance: float) -> void:
	if _is_dead or distance <= 0.0:
		return
	var dir: Vector2 = global_position - source_pos
	if dir.length_squared() <= 0.0001:
		dir = Vector2.RIGHT
	global_position += dir.normalized() * distance


func is_dead() -> bool:
	return _is_dead


func get_hp() -> int:
	return current_hp


func get_max_hp() -> int:
	return max_hp


func get_zombie_type() -> String:
	return zombie_type


# --- Цели и движение --------------------------------------------------------

## Цель для атаки прямо сейчас: костёр в зоне досягаемости, живой игрок,
## которого зомби коснулся по пути, или баррикада под носом.
func _pick_target() -> Node2D:
	var fire: Node2D = _get_campfire()
	if fire != null and _in_attack_position(fire):
		return fire
	# Живой игрок на пути к костру: зомби бьёт его, если дотянулся.
	var player: Node2D = _get_player()
	if player != null and _is_valid_target(player) and _in_attack_position(player):
		return player
	# _attack_target мог быть освобождён (баррикада разрушена) — проверяем
	# валидность через Variant-функцию до любых обращений к узлу.
	if is_instance_valid(_attack_target) and _is_valid_target(_attack_target) and _in_attack_position(_attack_target):
		return _attack_target
	return null


## Идёт к костру (единственный «компас» зомби) с учётом замедления.
func _move_towards_goal() -> void:
	var fire: Node2D = _get_campfire()
	if fire == null:
		velocity = Vector2.ZERO
		return
	var to_target: Vector2 = fire.global_position - global_position
	if to_target.length_squared() <= 0.0001:
		velocity = Vector2.ZERO
		return
	velocity = to_target.normalized() * _effective_speed()


func _effective_speed() -> float:
	return speed * (1.0 - _slow_factor)


## --- Оборотень: рывок вблизи цели -------------------------------------------
## При подходе к Костру (<= WEREWOLF_LUNGE_RANGE, но ещё не в контакте) оборотень
## раз в WEREWOLF_LUNGE_COOLDOWN сек делает короткий рывок к цели (×2.4 скорости
## на WEREWOLF_LUNGE_DURATION сек). Другие типы зомби этот код не затрагивает.
func _update_werewolf_lunge(delta: float) -> void:
	if zombie_type != "werewolf" or _is_dead:
		return
	if _lunge_cooldown_left > 0.0:
		_lunge_cooldown_left = maxf(_lunge_cooldown_left - delta, 0.0)
	if _lunge_time_left > 0.0:
		_lunge_time_left = maxf(_lunge_time_left - delta, 0.0)
		velocity = _lunge_dir * _effective_speed() * WEREWOLF_LUNGE_SPEED_MULTIPLIER
		return
	if _lunge_cooldown_left > 0.0:
		return
	var fire: Node2D = _get_campfire()
	if fire == null:
		return
	var to_fire: Vector2 = fire.global_position - global_position
	var dist: float = to_fire.length()
	if dist > WEREWOLF_LUNGE_RANGE or dist <= WEREWOLF_LUNGE_MIN_RANGE:
		return
	_lunge_dir = to_fire.normalized()
	_lunge_time_left = WEREWOLF_LUNGE_DURATION
	_lunge_cooldown_left = WEREWOLF_LUNGE_COOLDOWN


## --- Рычание зомби ----------------------------------------------------------

## Рычание при спавне (вызывает WaveSpawner после установки позиции зомби).
func play_spawn_groan() -> void:
	_play_groan()


## Позиционное рычание через SoundManager.play_at с общим кулдауном 2.5 с:
## спам от одновременного спавна/атаки волны исключён (статический таймстамп).
func _play_groan() -> void:
	if _is_dead:
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_groan_msec < GROAN_SHARED_COOLDOWN_MSEC:
		return
	_last_groan_msec = now_msec
	SoundManager.play_at(GROAN_SOUND_NAME, global_position, GROAN_SOUND_DB, GROAN_PITCH_VARIATION)


## Ловим цель, в которую физически упёрлись (баррикада или костёр), и
## переключаемся на её «ломание». Скан не прерывается уже выбранной целью:
## если зомби скользит вдоль стены, он всё равно начнёт её бить.
func _scan_for_barricade() -> void:
	for i in get_slide_collision_count():
		var collider: Object = get_slide_collision(i).get_collider()
		if not collider is Node2D:
			continue
		var node: Node2D = collider as Node2D
		if not (node.is_in_group(BARRICADE_GROUP) or node.is_in_group(CAMPFIRE_GROUP)):
			continue
		if _is_valid_target(node):
			_attack_target = node
			return


func _begin_attack(target: Node2D) -> void:
	_attack_target = target
	if _attack_timer != null and _attack_timer.is_stopped():
		_attack_timer.start()
		# Переход в атаку — рычим (с общим кулдауном 2.5 с, чтобы не спамило).
		_play_groan()


func _end_attack() -> void:
	if _attack_timer != null and not _attack_timer.is_stopped():
		_attack_timer.stop()
	# Сбрасываем цель только если она разрушена/удалена (проверка через
	# is_instance_valid внутри _is_valid_target — безопасно для freed-узлов).
	if not is_instance_valid(_attack_target) or not _is_valid_target(_attack_target):
		_attack_target = null


## Достаточно ли зомби близко к цели, чтобы бить.
## Учитываем габариты цели: зомби должен дотянуться до её коллизии (вплотную).
## Без этого костёр (радиус 22 + радиус зомби 10) с attack_range = 22
## физически недостижим и таймер атаки никогда бы не запускался.
## Аргумент — Variant: цель может быть уже освобождённым объектом (freed),
## поэтому проверка is_instance_valid идёт до любых приведений типов.
func _in_attack_position(target: Variant) -> bool:
	if not is_instance_valid(target):
		return false
	var node: Node2D = target as Node2D
	if node == null:
		return false
	var reach: float = maxf(attack_range, _body_radius + _target_extent_radius(node))
	return global_position.distance_to(node.global_position) <= reach + ATTACK_REACH_MARGIN


## «Габаритный» радиус коллизии цели от её центра до края.
## Для прямоугольника (баррикада) берём половину диагонали, чтобы не
## промахнуться при подходе по углу.
func _target_extent_radius(target: Node2D) -> float:
	var shape_node: CollisionShape2D = target.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or shape_node.shape == null:
		return 0.0
	var shape: Shape2D = shape_node.shape
	if shape is CircleShape2D:
		return (shape as CircleShape2D).radius
	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size * 0.5
		return half.length()
	if shape is CapsuleShape2D:
		var capsule: CapsuleShape2D = shape as CapsuleShape2D
		return maxf(capsule.radius, capsule.height * 0.5)
	return 0.0


## Тип аргумента — Variant, а НЕ Node2D: цель может быть уже освобождённым
## объектом (например, Barricade уничтожена прямо во время удара). Передача
## «previously freed» экземпляра в строго типизированный параметр Node2D
## вызывала бы ошибку, поэтому проверку is_instance_valid делаем самой первой
## строкой до любых приведений типов.
func _is_valid_target(target: Variant) -> bool:
	if not is_instance_valid(target):
		return false
	if target.has_method("is_destroyed") and target.is_destroyed():
		return false
	# Мёртвый игрок (до возрождения) — не цель.
	if target is Player and (target as Player).is_dead:
		return false
	return true


func _get_campfire() -> Node2D:
	if _campfire != null and is_instance_valid(_campfire):
		return _campfire
	var node: Node = get_tree().get_first_node_in_group(CAMPFIRE_GROUP)
	if node is Node2D:
		_campfire = node as Node2D
	else:
		_campfire = null
	return _campfire


## Живой игрок из группы "player" (или null, если его нет в сцене).
func _get_player() -> Node2D:
	if _player != null and is_instance_valid(_player):
		return _player
	var node: Node = get_tree().get_first_node_in_group(PLAYER_GROUP)
	if node is Node2D:
		_player = node as Node2D
	else:
		_player = null
	return _player


func _is_player_alive(player: Node2D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player is Player:
		return not (player as Player).is_dead
	return true


# --- Режим охранника --------------------------------------------------------

## Поведение охранника дневного ящика: стоит на посту, пока игрок далеко;
## при подходе ближе GUARD_AGGRO_RADIUS бежит за игроком и атакует его;
## при отходе игрока дальше GUARD_LEASH_RADIUS или его смерти возвращается на пост.
func _process_guard() -> void:
	var player: Node2D = _get_player()
	var player_alive: bool = _is_player_alive(player)
	var dist_to_post: float = INF
	if player_alive:
		dist_to_post = player.global_position.distance_to(_guard_pos)
	# Гистерезис: агримся на 180 px, отпускаем на 280 px или при смерти игрока.
	if player_alive and dist_to_post <= GUARD_AGGRO_RADIUS:
		_guard_aggro = true
	elif not player_alive or dist_to_post > GUARD_LEASH_RADIUS:
		_guard_aggro = false
	if not _guard_aggro:
		_attack_target = null
		_end_attack()
		_guard_return_to_post()
		return
	# Погоня за игроком: в зоне удара — бьём, иначе бежим к нему.
	if _in_attack_position(player):
		velocity = Vector2.ZERO
		_begin_attack(player)
	else:
		_end_attack()
		_chase_target(player)
	move_and_slide()


func _chase_target(target: Node2D) -> void:
	var to_target: Vector2 = target.global_position - global_position
	if to_target.length_squared() <= 0.0001:
		velocity = Vector2.ZERO
		return
	velocity = to_target.normalized() * _effective_speed()


func _guard_return_to_post() -> void:
	var to_post: Vector2 = _guard_pos - global_position
	if to_post.length_squared() <= GUARD_ARRIVE_EPSILON * GUARD_ARRIVE_EPSILON:
		velocity = Vector2.ZERO
		return
	velocity = to_post.normalized() * _effective_speed()
	move_and_slide()


# --- События таймеров -------------------------------------------------------

## Удар по цели раз в ATTACK_INTERVAL сек.
func _on_attack_tick() -> void:
	if _is_dead:
		return
	# Variant, а не Node2D: цель может быть уже freed (баррикада разрушена
	# другим зомби/турелью в этот же кадр) — не роняем игру ошибкой.
	var target: Variant = _attack_target
	if not is_instance_valid(target) or not _is_valid_target(target) or not _in_attack_position(target):
		return
	# Плевун выпускает летящий зелёный кислотный сгусток к цели.
	if zombie_type == "spitter":
		_spawn_acid_shot(target)
	if target.has_method("take_damage"):
		target.take_damage(damage)
	# Визуальный выпад в сторону цели (Tween по позиции спрайта, без шейдеров).
	_play_attack_lunge(target)


# --- Настройка характеристик ------------------------------------------------

func _apply_stats() -> void:
	var stats: Array = STATS.get(zombie_type, STATS["walker"]) as Array
	var base_hp: float = float(stats[0])
	var base_speed: float = float(stats[1])
	var base_damage: float = float(stats[2])
	var base_range: float = float(stats[3])
	var nights: float = float(maxi(_wave - 1, 0))
	max_hp = maxi(roundi(base_hp * (1.0 + nights * NIGHT_HP_FACTOR)), 1)
	damage = maxi(roundi(base_damage * (1.0 + nights * NIGHT_DAMAGE_FACTOR)), 1)
	speed = base_speed * (1.0 + nights * NIGHT_SPEED_FACTOR)
	if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_BLOOD_MOON):
		speed *= BLOOD_MOON_SPEED_MULTIPLIER
	attack_range = base_range
	# Визуал и коллизия зависят от типа (walker/runner/spitter/brute/golden/necromancer).
	_apply_type_visuals()
	if zombie_type == "golden":
		_golden_escape_left = GOLDEN_ESCAPE_TIME
		_golden_dir_ready = false
	elif zombie_type == "necromancer":
		# Некромант начинает призыв раннеров каждые NECROMANCER_SUMMON_INTERVAL сек.
		var timer: Timer = _setup_summon_timer()
		if timer.is_stopped():
			timer.start()
	current_hp = max_hp
	hp_changed.emit(current_hp, max_hp)


# --- Визуал типа ------------------------------------------------------------

## Запоминает базовые параметры спрайта и коллизии из сцены (до масштаба типа).
func _capture_base_visuals() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_base_sprite_scale = _sprite.scale
		_sprite_base_position = _sprite.position
		_base_sprite_texture = _sprite.texture
	_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		_base_shape_radius = (_collision_shape.shape as CircleShape2D).radius


## Создаёт два крошечных светящихся глаза (ColorRect 2x2) поверх спрайта.
## Глаза — дети корня зомби (не спрайта), чтобы тёмный оттенок типа не приглушал
## их цвет: ночью красные точки ярко читаются на затемнённом фоне.
func _build_eyes() -> void:
	if _eyes != null or _sprite == null:
		return
	_eyes = Node2D.new()
	_eyes.name = "Eyes"
	_eyes.z_index = 1
	_eyes.add_child(_make_eye("EyeLeft", EYE_LEFT_POSITION))
	_eyes.add_child(_make_eye("EyeRight", EYE_RIGHT_POSITION))
	add_child(_eyes)


## Один глаз: ColorRect размера EYE_SIZE заданного цвета EYE_COLOR.
func _make_eye(node_name: String, eye_position: Vector2) -> ColorRect:
	var eye: ColorRect = ColorRect.new()
	eye.name = node_name
	eye.color = EYE_COLOR
	eye.position = eye_position
	eye.size = EYE_SIZE
	eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return eye


## Применяет масштаб и оттенок по типу: walker = 1.0, runner = 0.85 (оранжевый),
## spitter = 1.0 (ядовито-зелёный), brute = 1.65 (тёмно-красный).
## Масштабируются спрайт и радиус CircleShape2D коллизии (радиус дублируется,
## чтобы не менять общий ресурс формы других зомби).
func _apply_type_visuals() -> void:
	_type_scale = float(TYPE_SCALE.get(zombie_type, 1.0))
	var tint: Color = DEFAULT_TINT
	if TYPE_TINT.has(zombie_type):
		tint = TYPE_TINT[zombie_type]
	_base_tint = tint
	if _sprite != null:
		_sprite.scale = _base_sprite_scale * _type_scale
		_apply_type_texture()
		_sprite.modulate = _current_sprite_tint()
	_body_radius = _base_shape_radius * _type_scale
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		var circle: CircleShape2D = (_collision_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		circle.radius = _body_radius
		_collision_shape.shape = circle
	if _shadow != null:
		_shadow.scale = Vector2.ONE * _type_scale
	if _eyes != null:
		_eyes.scale = Vector2.ONE * _type_scale
		# У типов с уникальным цветным спрайтом (некромант, горожанка, оборотень)
		# глаза уже нарисованы на спрайте — красные программные точки скрываем.
		_eyes.visible = not CUSTOM_SPRITE_TYPES.has(zombie_type)
	# Золотой носильщик получает яркое пульсирующее золотое свечение.
	if zombie_type == "golden":
		_build_golden_light()


## Ставит спрайт по типу: Некроманту / горожанке / оборотню — уникальный спрайт
## (с кэшем, чтобы не грузить каждый раз), остальным — исходный из сцены.
func _apply_type_texture() -> void:
	if _sprite == null:
		return
	match zombie_type:
		"necromancer":
			if _necromancer_texture == null:
				_necromancer_texture = load(NECROMANCER_SPRITE_PATH) as Texture2D
			if _necromancer_texture != null:
				_sprite.texture = _necromancer_texture
				return
		"girl":
			if _girl_texture == null:
				_girl_texture = load(GIRL_SPRITE_PATH) as Texture2D
			if _girl_texture != null:
				_sprite.texture = _girl_texture
				return
		"werewolf":
			if _werewolf_texture == null:
				_werewolf_texture = load(WEREWOLF_SPRITE_PATH) as Texture2D
			if _werewolf_texture != null:
				_sprite.texture = _werewolf_texture
				return
	if _base_sprite_texture != null:
		_sprite.texture = _base_sprite_texture


## Создаёт пульсирующее золотое свечение вокруг золотого носильщика (радиус ~45 px).
func _build_golden_light() -> void:
	if _golden_light != null and is_instance_valid(_golden_light):
		return
	_golden_light = PointLight2D.new()
	_golden_light.name = "GoldenGlow"
	_golden_light.texture = _make_golden_light_texture()
	_golden_light.color = GOLDEN_LIGHT_COLOR
	_golden_light.energy = GOLDEN_LIGHT_ENERGY
	_golden_light.texture_scale = GOLDEN_LIGHT_TEXTURE_SCALE
	_golden_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_golden_light)


## Радиальная текстура золотого света: белый градиент с alpha = 0 на краю.
func _make_golden_light_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	for stop in GOLDEN_LIGHT_GRADIENT_STOPS:
		var data: Array = stop as Array
		var offset: float = float(data[0])
		if offset <= 0.0 or offset >= 1.0:
			continue
		gradient.add_point(offset, Color(1.0, 1.0, 1.0, float(data[1])))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = GOLDEN_LIGHT_TEXTURE_SIZE
	texture.height = GOLDEN_LIGHT_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Пульсирующее золотое свечение: энергия плавно колеблется по sin().
func _update_golden_light(delta: float) -> void:
	if _golden_light == null or not is_instance_valid(_golden_light):
		return
	_golden_light_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_golden_light_time * GOLDEN_LIGHT_PULSE_SPEED)
	_golden_light.energy = GOLDEN_LIGHT_ENERGY + pulse * GOLDEN_LIGHT_ENERGY_PULSE


## Номер волны из DayNightManager (когда зомби заспавнен вручную, без configure()).
func _read_current_wave() -> int:
	var wave: int = DayNightManager.current_wave
	return maxi(wave, 1)


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_attack_target = null
	# Учёт убийств за забег для мини-цели «Убить 100 зомби».
	GameManager.record_zombie_kill()
	if _attack_timer != null:
		_attack_timer.stop()
	if _summon_timer != null:
		_summon_timer.stop()
	# Снимаем коллизию и физику: труп не мешает и не считается целью.
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	_award_gears()
	_play_death_sound()
	# «Кровавая луна»: при смерти зомби взрывается, раня соседних зомби.
	if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_BLOOD_MOON):
		_explode_on_death()
	_spawn_death_mark()
	died.emit()
	queue_free()


## Звук смерти зомби: обычные — SoundManager.play("zombie_die", -10.0, 0.14);
## боссы (brute, necromancer) — ниже тоном (pitch 0.75) и на 3 дБ громче.
func _play_death_sound() -> void:
	if DEATH_SOUND_BOSS_TYPES.has(zombie_type):
		SoundManager.play(DEATH_SOUND_NAME, DEATH_SOUND_BOSS_VOLUME_DB, DEATH_SOUND_PITCH_VARIATION, DEATH_SOUND_BOSS_PITCH)
		return
	SoundManager.play(DEATH_SOUND_NAME, DEATH_SOUND_VOLUME_DB, DEATH_SOUND_PITCH_VARIATION)


# --- Горение («Зажигательные патроны») --------------------------------------

## Тикает горение: раз в секунду наносит BURN_TICK_DAMAGE, по истечении
## BURN_DURATION_TICKS возвращает обычный оттенок спрайта.
func _update_burn(delta: float) -> void:
	if _burn_ticks_left <= 0.0:
		return
	_burn_tick_left -= delta
	if _burn_tick_left <= 0.0:
		_burn_tick_left += BURN_TICK_INTERVAL
		_burn_ticks_left -= BURN_TICK_INTERVAL
		take_damage(BURN_TICK_DAMAGE)
		if _burn_ticks_left <= 0.0 and not _is_dead:
			_extinguish()


func _extinguish() -> void:
	_burn_ticks_left = 0.0
	_burn_tick_left = 0.0
	_refresh_burn_tint()


func _refresh_burn_tint() -> void:
	if _sprite != null and not _is_dead:
		_sprite.modulate = _current_sprite_tint()


## Текущий цвет спрайта: базовый оттенок типа, смешанный с оранжевым при горении.
func _current_sprite_tint() -> Color:
	if _burn_ticks_left > 0.0:
		return _base_tint.lerp(BURN_TINT, BURN_TINT_WEIGHT)
	return _base_tint


# --- Взрыв при смерти («Кровавая луна») ------------------------------------

## Наносит урон соседним живым зомби в радиусе и рисует красную вспышку.
func _explode_on_death() -> void:
	_spawn_death_explosion_visual()
	if not is_inside_tree():
		return
	var radius_sq: float = BLOOD_MOON_EXPLOSION_RADIUS * BLOOD_MOON_EXPLOSION_RADIUS
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if node == self or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var enemy: Node2D = node as Node2D
		if global_position.distance_squared_to(enemy.global_position) > radius_sq:
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(BLOOD_MOON_EXPLOSION_DAMAGE)


## Полупрозрачный красный круг взрыва, плавно гаснет через Tween.
func _spawn_death_explosion_visual() -> void:
	var parent: Node = get_parent()
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var burst: Polygon2D = Polygon2D.new()
	burst.name = "BloodMoonBurst"
	burst.color = BLOOD_MOON_EXPLOSION_COLOR
	var points: PackedVector2Array = PackedVector2Array()
	for i in BLOOD_MOON_EXPLOSION_SEGMENTS:
		var angle: float = TAU * float(i) / float(BLOOD_MOON_EXPLOSION_SEGMENTS)
		points.append(Vector2.RIGHT.rotated(angle) * BLOOD_MOON_EXPLOSION_RADIUS)
	burst.polygon = points
	burst.z_index = 1
	parent.add_child(burst)
	burst.global_position = global_position
	var tween: Tween = burst.create_tween()
	tween.tween_property(burst, "modulate:a", 0.0, BLOOD_MOON_EXPLOSION_FADE_TIME)
	tween.tween_callback(burst.queue_free)


## Оставляет на земле крошечное пиксельное пятно с косточкой (z_index = -44),
## плавно исчезающее за DEATH_MARK_FADE_TIME (4 с) через Tween.
func _spawn_death_mark() -> void:
	var parent: Node = get_parent()
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mark: Node2D = Node2D.new()
	mark.name = "DeathMark"
	mark.z_index = DEATH_MARK_Z_INDEX
	mark.z_as_relative = false
	mark.scale = Vector2.ONE * clampf(_type_scale, 1.0, 1.8)
	var spot: ColorRect = _make_death_mark_rect("Spot", -DEATH_MARK_SPOT_SIZE * 0.5, DEATH_MARK_SPOT_SIZE, DEATH_MARK_SPOT_COLOR)
	mark.add_child(spot)
	var bone: ColorRect = _make_death_mark_rect(
		"Bone", Vector2(-DEATH_MARK_BONE_SIZE.x * 0.5, -3.0), DEATH_MARK_BONE_SIZE, DEATH_MARK_BONE_COLOR)
	mark.add_child(bone)
	var knob: ColorRect = _make_death_mark_rect(
		"BoneKnob", Vector2(-DEATH_MARK_BONE_SIZE.x * 0.5 - 1.0, -4.0), Vector2(2.0, 3.0), DEATH_MARK_BONE_COLOR)
	mark.add_child(knob)
	parent.add_child(mark)
	mark.global_position = global_position + DEATH_MARK_OFFSET
	var tween: Tween = mark.create_tween()
	tween.tween_property(mark, "modulate:a", 0.0, DEATH_MARK_FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(mark.queue_free)


## Пиксельный прямоугольник следа гибели (ColorRect, не перехватывает мышь).
func _make_death_mark_rect(node_name: String, rect_position: Vector2, rect_size: Vector2, color: Color) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.name = node_name
	rect.position = rect_position
	rect.size = rect_size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Спавнит физические шестерёнки на земле: 20% шанс за обычного зомби,
## 100% за brute. Шестерёнка притягивается магнитом к игроку (GearPickup).
func _award_gears() -> void:
	if zombie_type == "golden":
		_award_golden_loot()
		return
	var is_brute: bool = zombie_type == "brute"
	if not is_brute and randf() > GEAR_CHANCE:
		return
	var amount: int = GEAR_AMOUNT_BRUTE if is_brute else GEAR_AMOUNT_NORMAL
	# «Густой туман»: с зомби падает ×2 шестерёнок.
	if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_FOG):
		amount *= FOG_GEAR_MULTIPLIER
	var parent: Node = get_parent()
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		GearPickup.spawn(parent, global_position, amount)
	else:
		# Подстраховка, если зомби вне дерева: начисляем сразу.
		GameManager.add_resource(GameManager.RES_GEARS, amount)


# --- Золотой носильщик (golden) ----------------------------------------------

## Движение золотого: бежит по прямой через карту мимо лагеря, никого не атакует,
## скользит вдоль препятствий; по истечении GOLDEN_ESCAPE_TIME исчезает без добычи.
func _process_golden(delta: float) -> void:
	if not _golden_dir_ready:
		_init_golden_direction()
	_golden_escape_left = maxf(_golden_escape_left - delta, 0.0)
	if _golden_escape_left <= 0.0:
		_escape_golden()
		return
	velocity = _golden_dir * _effective_speed()
	move_and_slide()
	_update_golden_light(delta)
	# Упёрся в баррикаду/постройку — подворачиваем направление по нормали
	# столкновения, чтобы проскочить вдоль стены и не застрять.
	for i in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(i)
		var normal: Vector2 = collision.get_normal()
		if normal.length_squared() <= 0.0001:
			continue
		var slid: Vector2 = _golden_dir.slide(normal)
		if slid.length_squared() > 0.0001:
			_golden_dir = slid.normalized()
		else:
			_golden_dir = normal.rotated(PI * 0.5)


## Направление рывка — на Костёр с разбросом ±GOLDEN_DIRECTION_SPREAD, чтобы
## носильщик пронёсся сквозь карту мимо лагеря, а не врезался в Костёр.
func _init_golden_direction() -> void:
	_golden_dir_ready = true
	var fire: Node2D = _get_campfire()
	var base: Vector2 = Vector2.RIGHT
	if fire != null:
		var to_fire: Vector2 = fire.global_position - global_position
		if to_fire.length_squared() > 0.0001:
			base = to_fire.normalized()
	_golden_dir = base.rotated(randf_range(-GOLDEN_DIRECTION_SPREAD, GOLDEN_DIRECTION_SPREAD))


## Побег: золотой исчезает без добычи и не засчитывается как убитый.
func _escape_golden() -> void:
	if _is_dead:
		return
	_is_dead = true
	_attack_target = null
	if _attack_timer != null:
		_attack_timer.stop()
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	var parent: Node = get_parent()
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		FloatingText.spawn(parent, global_position + Vector2(0.0, DAMAGE_TEXT_OFFSET_Y), GOLDEN_ESCAPE_TEXT, GOLDEN_ESCAPE_TEXT_COLOR)
	queue_free()


## Добыча с золотого: всегда GOLDEN_GEARS шестерёнок (×2 при «Густом тумане»)
## и ресурсный ящик LootCrate на месте гибели.
func _award_golden_loot() -> void:
	var amount: int = GOLDEN_GEARS
	if DayNightManager.has_night_modifier(DayNightManager.NIGHT_MODIFIER_FOG):
		amount *= FOG_GEAR_MULTIPLIER
	var parent: Node = get_parent()
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		GearPickup.spawn(parent, global_position, amount)
		_spawn_golden_crate(parent)
		FloatingText.spawn(parent, global_position + Vector2(0.0, DAMAGE_TEXT_OFFSET_Y), GOLDEN_LOOT_TEXT % amount, GOLDEN_LOOT_TEXT_COLOR)
	else:
		GameManager.add_resource(GameManager.RES_GEARS, amount)


## Спавнит ресурсный ящик LootCrate в точке гибели золотого (если сцена доступна).
func _spawn_golden_crate(parent: Node) -> void:
	var crate_scene: PackedScene = load(GOLDEN_LOOT_CRATE_PATH) as PackedScene
	if crate_scene == null:
		return
	var crate: Node = crate_scene.instantiate()
	if crate == null:
		return
	parent.add_child(crate)
	if crate is Node2D:
		(crate as Node2D).global_position = global_position + GOLDEN_CRATE_OFFSET


# --- Некромант (necromancer) -------------------------------------------------

## Возвращает Timer призыва с именем "SummonTimer" (берёт существующий или создаёт).
func _setup_summon_timer() -> Timer:
	if _summon_timer != null:
		return _summon_timer
	_summon_timer = get_node_or_null("SummonTimer") as Timer
	if _summon_timer == null:
		_summon_timer = Timer.new()
		_summon_timer.name = "SummonTimer"
		add_child(_summon_timer)
	_summon_timer.wait_time = NECROMANCER_SUMMON_INTERVAL
	_summon_timer.one_shot = false
	_summon_timer.autostart = false
	if not _summon_timer.timeout.is_connected(_on_summon_tick):
		_summon_timer.timeout.connect(_on_summon_tick)
	return _summon_timer


## Тик призыва: NECROMANCER_SUMMON_COUNT раннеров появляются вокруг некроманта.
func _on_summon_tick() -> void:
	if _is_dead:
		return
	# Лимит призыва: если живых врагов уже >= NECROMANCER_MAX_ENEMIES — не спавним раннеров.
	if _count_living_enemies() >= NECROMANCER_MAX_ENEMIES:
		return
	for _i in NECROMANCER_SUMMON_COUNT:
		_summon_runner()
	var parent: Node = get_parent()
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		FloatingText.spawn(parent, global_position + Vector2(0.0, DAMAGE_TEXT_OFFSET_Y * _type_scale), NECROMANCER_SUMMON_TEXT, NECROMANCER_SUMMON_TEXT_COLOR)


## Количество живых врагов в группе "enemies" (для лимита призыва Некроманта).
func _count_living_enemies() -> int:
	if not is_inside_tree():
		return 0
	var count: int = 0
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if node.is_queued_for_deletion():
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		count += 1
	return count


## Просит WaveSpawner (группа "wave_spawner") создать раннера рядом с некромантом.
func _summon_runner() -> void:
	if not is_inside_tree():
		return
	var spawner: Node = get_tree().get_first_node_in_group(WAVE_SPAWNER_GROUP)
	if spawner == null or not spawner.has_method("spawn_summon"):
		return
	var angle: float = randf() * TAU
	var offset: Vector2 = Vector2(cos(angle), sin(angle)) * NECROMANCER_SUMMON_RADIUS
	spawner.call("spawn_summon", NECROMANCER_SUMMON_TYPE, _wave, global_position + offset)


# --- Полоска HP -------------------------------------------------------------

## Создаёт компактную тень под основанием зомби (оврал, z_index = -1).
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


## Создаёт компактную полоску HP над зомби: ColorRect-фон + цветная заливка.
## Изначально скрыта и показывается только при получении урона.
func _build_hp_bar() -> void:
	if _hp_bar != null:
		return
	_hp_bar = Node2D.new()
	_hp_bar.name = "HpBar"
	_hp_bar.position = Vector2(0.0, HP_BAR_OFFSET_Y * _type_scale)
	_hp_bar.z_index = 5
	_hp_bar.visible = false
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
func _refresh_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = 0.0
	if max_hp > 0:
		ratio = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	_hp_bar_fill.size = Vector2(HP_BAR_WIDTH * ratio, HP_BAR_HEIGHT)
	_hp_bar_fill.color = HP_BAR_EMPTY_COLOR.lerp(HP_BAR_FULL_COLOR, ratio)


## Реакция на изменение HP (например, смена характеристик) без показа полоски.
func _on_hp_changed(_current_hp: int, _max_hp: int) -> void:
	_refresh_hp_bar()


# --- Фидбек и таймеры -------------------------------------------------------

func _play_hit_feedback() -> void:
	if not is_inside_tree():
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
		# Предыдущая вспышка ещё шла — возвращаем сохранённый цвет до старта новой.
		modulate = _flash_restore_color
	_flash_restore_color = modulate
	modulate = HIT_FLASH_COLOR
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "modulate", _flash_restore_color, HIT_FLASH_TIME)


## Покачивание спрайта при ходьбе: rotation = sin(фаза) * WALK_SWAY_AMPLITUDE.
## В покое и во время удара спрайт выравнивается (rotation = 0).
func _update_walk_sway(delta: float) -> void:
	if _sprite == null:
		return
	var sway_rotation: float = 0.0
	if velocity.length_squared() > 1.0:
		_walk_time += delta
		sway_rotation = sin(_walk_time * WALK_SWAY_SPEED) * WALK_SWAY_AMPLITUDE
	else:
		_walk_time = 0.0
	_sprite.rotation = sway_rotation
	# Глаза повторяют покачивание спрайта, оставаясь в его системе координат.
	if _eyes != null:
		_eyes.rotation = sway_rotation


## Выпад спрайта в сторону цели при ударе: смещение вперёд и возврат назад.
## Аргумент — Variant: цель может быть уже освобождённым объектом (freed).
func _play_attack_lunge(target: Variant) -> void:
	if _sprite == null or not is_inside_tree():
		return
	if _lunge_tween != null and _lunge_tween.is_valid():
		_lunge_tween.kill()
		_sprite.position = _sprite_base_position
	var dir: Vector2 = Vector2.RIGHT
	if is_instance_valid(target) and target is Node2D:
		var to_target: Vector2 = (target as Node2D).global_position - global_position
		if to_target.length_squared() > 0.0001:
			dir = to_target.normalized()
	var lunge_pos: Vector2 = _sprite_base_position + dir * ATTACK_LUNGE_DISTANCE
	_lunge_tween = create_tween()
	_lunge_tween.tween_property(_sprite, "position", lunge_pos, ATTACK_LUNGE_TIME)
	_lunge_tween.tween_property(_sprite, "position", _sprite_base_position, ATTACK_LUNGE_BACK_TIME)


## Кислотный сгусток spitter: зелёный Polygon2D летит от зомби к цели за
## ACID_SHOT_TIME (0.2с) через Tween и удаляется по завершении.
func _spawn_acid_shot(target: Variant) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	if not is_instance_valid(target) or not (target is Node2D):
		return
	var target_node: Node2D = target as Node2D
	var blob: Polygon2D = Polygon2D.new()
	blob.name = "AcidShot"
	blob.polygon = _make_acid_blob()
	blob.color = ACID_SHOT_COLOR
	blob.z_index = ACID_SHOT_Z_INDEX
	blob.z_as_relative = false
	get_parent().add_child(blob)
	blob.global_position = global_position + ACID_SHOT_OFFSET
	var end_pos: Vector2 = target_node.global_position
	var tween: Tween = blob.create_tween()
	tween.tween_property(blob, "global_position", end_pos, ACID_SHOT_TIME)
	tween.tween_callback(blob.queue_free)


## Точки окружности-сгустка с лёгкой органичной неровностью края.
func _make_acid_blob() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in ACID_SHOT_SEGMENTS:
		var angle: float = TAU * float(i) / float(ACID_SHOT_SEGMENTS)
		var radius: float = ACID_SHOT_RADIUS * (1.0 + 0.15 * sin(angle * 3.0))
		points.append(Vector2.RIGHT.rotated(angle) * radius)
	return points


func _announce_hp() -> void:
	hp_changed.emit(current_hp, max_hp)


## Возвращает Timer атаки с именем "AttackTimer" (берёт существующий или создаёт).
func _setup_attack_timer() -> Timer:
	var timer: Timer = get_node_or_null("AttackTimer") as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "AttackTimer"
		add_child(timer)
	timer.wait_time = ATTACK_INTERVAL
	timer.one_shot = false
	timer.autostart = false
	if not timer.timeout.is_connected(_on_attack_tick):
		timer.timeout.connect(_on_attack_tick)
	return timer
