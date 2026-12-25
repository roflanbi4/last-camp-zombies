extends Node
## GameManager — глобальный автолоад ("GameManager") с ресурсами лагеря.
##
## Хранит wood / scrap / gears, уведомляет UI через сигналы и даёт
## стабильные публичные методы add_resource() и spend_resources().
##
## Автолоады не пишутся в этот файл: зарегистрируй GameManager.gd в
## Project Settings -> Globals -> Autoload (см. инструкцию в конце).

## Строковые ключи ресурсов (единый источник правды для всех скриптов).
const RES_WOOD: String = "wood"
const RES_SCRAP: String = "scrap"
const RES_GEARS: String = "gears"

## Сигнал об изменении складских ресурсов (для HUD). gears сюда не входит.
signal resources_changed(wood: int, scrap: int)
## Сигнал об изменении мета-валюты (шестерёнки за убийства / боссов).
signal gears_changed(gears: int)

var wood: int = 0
var scrap: int = 0
var gears: int = 0
## Шестерёнки, заработанные только в текущем забеге (для экрана поражения).
var run_gears: int = 0

## Постоянная мета-прокачка (сохраняется между забегами через YandexSDK).
## Ключ -> текущий уровень. Цена следующего уровня: META_COST_BASE * (lvl + 1) шестерёнок.
const META_COST_BASE: int = 20
const META_SAVE_KEY: String = "meta_upgrades"
## Ключ сохранения максимальной пережитой волны.
const BEST_WAVE_SAVE_KEY: String = "best_wave"
## Максимальная пережитая волна за всё время (рекорд для главного меню).
var best_wave: int = 0

## --- Мини-цели (достижения) --------------------------------------------------
## Ключ сохранения статуса выполнения достижений.
const ACHIEVEMENTS_SAVE_KEY: String = "achievements"
const ACH_WAVE_SURVIVOR: String = "survive_5_nights"
const ACH_TURRET_BUILDER: String = "build_4_turrets"
const ACH_ZOMBIE_SLAYER: String = "kill_100_zombies"
## Описание 3 целей: id, подпись, цель за забег и награда в шестерёнках.
const ACHIEVEMENTS_INFO: Array = [
	{"id": ACH_WAVE_SURVIVOR, "title": "Пережить 5 ночей", "target": 5, "reward": 30},
	{"id": ACH_TURRET_BUILDER, "title": "Построить 4 турели за забег", "target": 4, "reward": 25},
	{"id": ACH_ZOMBIE_SLAYER, "title": "Убить 100 зомби за забег", "target": 100, "reward": 40},
]
## Статус выполнения достижений (сохраняется между забегами).
var achievements: Dictionary = {
	ACH_WAVE_SURVIVOR: false,
	ACH_TURRET_BUILDER: false,
	ACH_ZOMBIE_SLAYER: false,
}
## Прогресс текущего забега: пережитые волны, построенные турели, убитые зомби.
var run_waves_survived: int = 0
var run_turrets_built: int = 0
var run_zombies_killed: int = 0
## Сигнал об изменении статуса достижений (для главного меню).
signal achievements_changed(achievements: Dictionary)
## Флаг: после reload_current_scene сразу начать новый забег (кнопка «Перезапустить»).
var auto_start_run: bool = false
const META_UPGRADE_IDS: Array[String] = [
	"start_wood_lvl",
	"campfire_hp_lvl",
	"global_damage_lvl",
	"worker_speed_lvl",
	"hero_capacity_lvl",
	"start_scrap_lvl",
	"player_speed_lvl",
	"ability_cooldown_lvl",
	"campfire_armor_lvl",
]
## Максимальные уровни для отдельных улучшений (0/отсутствие = без лимита).
## «Укрепление Костра» ограничено 5 уровнями (−8% урона за уровень, до −40%).
const META_MAX_LEVELS: Dictionary = {
	"campfire_armor_lvl": 5,
}
signal meta_upgrades_changed(upgrades: Dictionary)
var meta_upgrades: Dictionary = {
	"start_wood_lvl": 0,
	"campfire_hp_lvl": 0,
	"global_damage_lvl": 0,
	"worker_speed_lvl": 0,
	"hero_capacity_lvl": 0,
	"start_scrap_lvl": 0,
	"player_speed_lvl": 0,
	"ability_cooldown_lvl": 0,
	"campfire_armor_lvl": 0,
}

## Ключи модулей (активные предметы из ящиков и карточек).
const MODULE_GRENADE: String = "grenade_module"
const MODULE_DRONE: String = "drone_module"

## --- Оружие героя (покупается за дерево/лом внутри забега) --------------------
const WEAPON_PISTOL: String = "pistol"
const WEAPON_SHOTGUN: String = "shotgun"
const WEAPON_RIFLE: String = "rifle"
## Порядок оружия в HUD (клавиши 1/2/3).
const WEAPON_IDS: Array[String] = [WEAPON_PISTOL, WEAPON_SHOTGUN, WEAPON_RIFLE]
## Подписи оружия для кнопок HUD.
const WEAPON_TITLES: Dictionary = {
	WEAPON_PISTOL: "Пистолет",
	WEAPON_SHOTGUN: "Дробовик",
	WEAPON_RIFLE: "Автомат",
}
## Цена покупки оружия в дереве/ломе (пистолет есть с самого начала).
const WEAPON_COSTS: Dictionary = {
	WEAPON_PISTOL: {"wood": 0, "scrap": 0},
	WEAPON_SHOTGUN: {"wood": 25, "scrap": 15},
	WEAPON_RIFLE: {"wood": 35, "scrap": 30},
}
## Купленное оружие текущего забега (сбрасывается в start_new_run).
var owned_weapons: Dictionary = {
	WEAPON_PISTOL: true,
	WEAPON_SHOTGUN: false,
	WEAPON_RIFLE: false,
}
## Активное оружие героя (ключ из WEAPON_IDS).
var active_weapon: String = WEAPON_PISTOL
## Сигнал о смене/покупке оружия (HUD перекрашивает кнопки, Player меняет спрайт).
signal weapon_changed(weapon_id: String)

## --- Прокачка героя за забег (за дерево/лом, сбрасывается в start_new_run) ---
const HERO_UPGRADE_DAMAGE: String = "hero_damage_lvl"
const HERO_UPGRADE_HP: String = "hero_hp_lvl"
const HERO_UPGRADE_CAPACITY: String = "hero_capacity_lvl"
const HERO_UPGRADE_COOLDOWN: String = "hero_cooldown_lvl"
const HERO_UPGRADE_IDS: Array[String] = [
	HERO_UPGRADE_DAMAGE,
	HERO_UPGRADE_HP,
	HERO_UPGRADE_CAPACITY,
	HERO_UPGRADE_COOLDOWN,
]
## Максимальный уровень любого улучшения героя.
const HERO_UPGRADE_MAX_LEVEL: int = 5
## Подписи улучшений героя (для окна «Герой»).
const HERO_UPGRADE_TITLES: Dictionary = {
	HERO_UPGRADE_DAMAGE: "Урон оружия +20%",
	HERO_UPGRADE_HP: "Здоровье героя +25",
	HERO_UPGRADE_CAPACITY: "Рюкзак +3",
	HERO_UPGRADE_COOLDOWN: "Перезарядка навыков −10%",
}
## Базовая цена 1-го уровня; цена следующего уровня = база * (уровень + 1).
const HERO_UPGRADE_BASE_COSTS: Dictionary = {
	HERO_UPGRADE_DAMAGE: {"wood": 15, "scrap": 5},
	HERO_UPGRADE_HP: {"wood": 15, "scrap": 5},
	HERO_UPGRADE_CAPACITY: {"wood": 12, "scrap": 4},
	HERO_UPGRADE_COOLDOWN: {"wood": 15, "scrap": 10},
}
## Текущие уровни улучшений героя в забеге.
var hero_upgrades: Dictionary = {
	HERO_UPGRADE_DAMAGE: 0,
	HERO_UPGRADE_HP: 0,
	HERO_UPGRADE_CAPACITY: 0,
	HERO_UPGRADE_COOLDOWN: 0,
}
## Сигнал об изменении уровней улучшений героя (Player обновляет HP/рюкзак, HUD — окно).
signal hero_upgrades_changed(upgrades: Dictionary)

## Базовые значения модификаторов забега. Системы читают их через get_modifier().
const DEFAULT_MODIFIERS: Dictionary = {
	"turret_damage_mult": 1.0,
	"worker_speed_mult": 1.0,
	"worker_capacity_bonus": 0,
	"barricade_hp_mult": 1.0,
	"player_speed_mult": 1.0,
	"gather_yield_bonus": 0,
	"has_grenade_module": false,
	"has_drone_module": false,
	"campfire_hp_bonus": 0,
	"start_wood_bonus": 0,
	# Мета-улучшения (переносятся из meta_upgrades в _apply_meta_bonuses).
	"start_scrap_bonus": 0,
	"hero_capacity_bonus": 0,
	"ability_cooldown_mult": 1.0,
	"campfire_damage_reduction": 0.0,
	# Карточки-синергии (уникальные, берутся один раз).
	"incendiary_ammo": false,
	"scavenger_magnet": false,
	"campfire_shockwave": false,
	"double_hire": false,
	# Карточки Пакета 3: модификаторы стрельбы героя (уникальные, берутся один раз).
	"sniper_accuracy": false,
	"supersonic_bullets": false,
	"fast_reload": false,
	"armor_piercing": false,
	"ricochet": false,
	"critical_shot": false,
	"vampirism": false,
	"cassette_grenade": false,
	# Прокачка героя за забег (переносится из hero_upgrades в _apply_hero_bonuses).
	"hero_damage_mult": 1.0,
	"hero_hp_bonus": 0,
	"hero_extra_capacity": 0,
	"hero_cooldown_mult": 1.0,
}

## Сигнал о применении карточки улучшения (для логов/HUD).
signal upgrade_applied(card_id: String)

## Модификаторы текущего забега (сбрасываются через reset_run_modifiers()).
var modifiers: Dictionary = DEFAULT_MODIFIERS.duplicate(true)


## Начисляет ресурс указанного типа. Значения <= 0 игнорируются.
func add_resource(res_type: String, amount: int) -> void:
	if amount <= 0:
		return
	match res_type:
		RES_WOOD:
			wood += amount
		RES_SCRAP:
			scrap += amount
		RES_GEARS:
			gears += amount
			run_gears += amount
			gears_changed.emit(gears)
			return
		_:
			push_warning("GameManager.add_resource(): неизвестный ресурс '%s'." % res_type)
			return
	resources_changed.emit(wood, scrap)


## Списывает wood/scrap. Возвращает true, если обоих хватало и списание прошло.
func spend_resources(wood_cost: int, scrap_cost: int) -> bool:
	if wood_cost < 0 or scrap_cost < 0:
		return false
	if wood < wood_cost or scrap < scrap_cost:
		return false
	wood -= wood_cost
	scrap -= scrap_cost
	resources_changed.emit(wood, scrap)
	return true


## Текущее количество ресурса по строковому ключу (0, если тип неизвестен).
func get_resource(res_type: String) -> int:
	match res_type:
		RES_WOOD:
			return wood
		RES_SCRAP:
			return scrap
		RES_GEARS:
			return gears
		_:
			return 0


## Сбрасывает модификаторы забега к базовым значениям (новый забег / после смерти).
func reset_run_modifiers() -> void:
	modifiers = DEFAULT_MODIFIERS.duplicate(true)
	_apply_meta_bonuses()
	_apply_hero_bonuses()


## Переносит уровни прокачки героя за забег в модификаторы:
## hero_damage_lvl -> hero_damage_mult (+20% урона оружия за уровень);
## hero_hp_lvl -> hero_hp_bonus (+25 макс. HP за уровень);
## hero_capacity_lvl -> hero_extra_capacity (+3 к рюкзаку за уровень);
## hero_cooldown_lvl -> hero_cooldown_mult (−10% КД рывка и гранаты за уровень).
func _apply_hero_bonuses() -> void:
	var dmg_lvl: int = int(hero_upgrades.get(HERO_UPGRADE_DAMAGE, 0))
	modifiers["hero_damage_mult"] = 1.0 + 0.2 * float(dmg_lvl)
	var hp_lvl: int = int(hero_upgrades.get(HERO_UPGRADE_HP, 0))
	modifiers["hero_hp_bonus"] = 25 * hp_lvl
	var cap_lvl: int = int(hero_upgrades.get(HERO_UPGRADE_CAPACITY, 0))
	modifiers["hero_extra_capacity"] = 3 * cap_lvl
	var cd_lvl: int = int(hero_upgrades.get(HERO_UPGRADE_COOLDOWN, 0))
	modifiers["hero_cooldown_mult"] = clampf(1.0 - 0.1 * float(cd_lvl), 0.2, 1.0)


## Уровень улучшения героя (0, если улучшение неизвестно).
func get_hero_upgrade_level(upgrade_id: String) -> int:
	return int(hero_upgrades.get(upgrade_id, 0))


## Достигнут ли максимальный уровень улучшения героя.
func is_hero_upgrade_maxed(upgrade_id: String) -> bool:
	return get_hero_upgrade_level(upgrade_id) >= HERO_UPGRADE_MAX_LEVEL


## Цена следующего уровня улучшения героя: {"wood": N, "scrap": M}.
func get_hero_upgrade_cost(upgrade_id: String) -> Dictionary:
	var base: Dictionary = HERO_UPGRADE_BASE_COSTS.get(upgrade_id, {"wood": 0, "scrap": 0})
	var lvl: int = get_hero_upgrade_level(upgrade_id)
	return {"wood": int(base["wood"]) * (lvl + 1), "scrap": int(base["scrap"]) * (lvl + 1)}


## Покупка улучшения героя за дерево/лом. Возвращает true при успехе.
func buy_hero_upgrade(upgrade_id: String) -> bool:
	if not HERO_UPGRADE_IDS.has(upgrade_id):
		push_warning("GameManager.buy_hero_upgrade(): неизвестное улучшение '%s'." % upgrade_id)
		return false
	if is_hero_upgrade_maxed(upgrade_id):
		return false
	var cost: Dictionary = get_hero_upgrade_cost(upgrade_id)
	if not spend_resources(int(cost["wood"]), int(cost["scrap"])):
		return false
	hero_upgrades[upgrade_id] = get_hero_upgrade_level(upgrade_id) + 1
	_apply_hero_bonuses()
	hero_upgrades_changed.emit(hero_upgrades)
	return true


## Сброс прокачки героя и оружия к стартовым значениям (новый забег).
func reset_hero_run_state() -> void:
	for key in HERO_UPGRADE_IDS:
		hero_upgrades[key] = 0
	for key in WEAPON_IDS:
		owned_weapons[key] = key == WEAPON_PISTOL
	active_weapon = WEAPON_PISTOL
	_apply_hero_bonuses()
	hero_upgrades_changed.emit(hero_upgrades)
	weapon_changed.emit(active_weapon)


## Активное оружие героя (WEAPON_PISTOL / WEAPON_SHOTGUN / WEAPON_RIFLE).
func get_active_weapon() -> String:
	return active_weapon


## Куплено ли оружие в текущем забеге.
func is_weapon_owned(weapon_id: String) -> bool:
	return bool(owned_weapons.get(weapon_id, false))


## Цена оружия: {"wood": N, "scrap": M} (у пистолета — нули).
func get_weapon_cost(weapon_id: String) -> Dictionary:
	var cost: Dictionary = WEAPON_COSTS.get(weapon_id, {"wood": 0, "scrap": 0})
	return {"wood": int(cost["wood"]), "scrap": int(cost["scrap"])}


## Выбирает оружие. Если оно ещё не куплено — пытается купить за дерево/лом.
## Возвращает true, если оружие стало активным (покупка прошла или уже было).
func select_weapon(weapon_id: String) -> bool:
	if not WEAPON_IDS.has(weapon_id):
		push_warning("GameManager.select_weapon(): неизвестное оружие '%s'." % weapon_id)
		return false
	if not is_weapon_owned(weapon_id):
		var cost: Dictionary = get_weapon_cost(weapon_id)
		if not spend_resources(int(cost["wood"]), int(cost["scrap"])):
			return false
		owned_weapons[weapon_id] = true
	active_weapon = weapon_id
	weapon_changed.emit(active_weapon)
	return true


## Переносит мета-бонусы в модификаторы забега.
## start_wood_lvl -> стартовое дерево (+30 за уровень, выдаётся сразу);
## campfire_hp_lvl -> campfire_hp_bonus (+50 HP за уровень, читает Campfire.gd);
## global_damage_lvl -> turret_damage_mult (+10% за уровень);
## worker_speed_lvl -> worker_speed_mult (+8% за уровень);
## hero_capacity_lvl -> hero_capacity_bonus (+3 вместимости рюкзака героя);
## start_scrap_lvl -> стартовый лом (+5 за уровень, выдаётся сразу);
## player_speed_lvl -> player_speed_mult (+6% скорости бега игрока);
## ability_cooldown_lvl -> ability_cooldown_mult (−8% КД рывка и гранаты);
## campfire_armor_lvl -> campfire_damage_reduction (−8% урона по Костру, макс. 5 ур.).
func _apply_meta_bonuses() -> void:
	var dmg_lvl: int = int(meta_upgrades["global_damage_lvl"])
	var worker_speed_lvl: int = int(meta_upgrades["worker_speed_lvl"])
	modifiers["turret_damage_mult"] = float(modifiers["turret_damage_mult"]) * (1.0 + 0.1 * dmg_lvl)
	modifiers["worker_speed_mult"] = float(modifiers["worker_speed_mult"]) * (1.0 + 0.08 * worker_speed_lvl)
	modifiers["campfire_hp_bonus"] = int(meta_upgrades["campfire_hp_lvl"]) * 50
	var start_wood: int = int(meta_upgrades["start_wood_lvl"]) * 30
	modifiers["start_wood_bonus"] = start_wood
	add_resource(RES_WOOD, start_wood)
	# --- 5 новых улучшений ---
	modifiers["hero_capacity_bonus"] = int(meta_upgrades["hero_capacity_lvl"]) * 3
	var start_scrap: int = int(meta_upgrades["start_scrap_lvl"]) * 5
	modifiers["start_scrap_bonus"] = start_scrap
	add_resource(RES_SCRAP, start_scrap)
	var player_speed_lvl: int = int(meta_upgrades["player_speed_lvl"])
	modifiers["player_speed_mult"] = float(modifiers["player_speed_mult"]) * (1.0 + 0.06 * player_speed_lvl)
	var cooldown_lvl: int = int(meta_upgrades["ability_cooldown_lvl"])
	modifiers["ability_cooldown_mult"] = clampf(1.0 - 0.08 * float(cooldown_lvl), 0.2, 1.0)
	var armor_lvl: int = mini(int(meta_upgrades["campfire_armor_lvl"]), get_meta_max_level("campfire_armor_lvl"))
	modifiers["campfire_damage_reduction"] = clampf(0.08 * float(armor_lvl), 0.0, 0.4)


## Максимальный уровень мета-улучшения (0 — без ограничения).
func get_meta_max_level(upgrade_id: String) -> int:
	return int(META_MAX_LEVELS.get(upgrade_id, 0))


## Достигнут ли максимальный уровень улучшения (для ограниченных улучшений).
func is_meta_maxed(upgrade_id: String) -> bool:
	var max_lvl: int = get_meta_max_level(upgrade_id)
	if max_lvl <= 0:
		return false
	return int(meta_upgrades.get(upgrade_id, 0)) >= max_lvl


## Стоимость следующего уровня улучшения в шестерёнках.
func get_meta_cost(upgrade_id: String) -> int:
	return META_COST_BASE * (int(meta_upgrades.get(upgrade_id, 0)) + 1)


## Покупка мета-улучшения за шестерёнки. Сохраняет прогресс при успехе.
func buy_meta_upgrade(upgrade_id: String) -> bool:
	if not META_UPGRADE_IDS.has(upgrade_id):
		push_warning("GameManager.buy_meta_upgrade(): неизвестное улучшение '%s'." % upgrade_id)
		return false
	if is_meta_maxed(upgrade_id):
		return false
	var cost: int = get_meta_cost(upgrade_id)
	if gears < cost:
		return false
	gears -= cost
	meta_upgrades[upgrade_id] = int(meta_upgrades[upgrade_id]) + 1
	gears_changed.emit(gears)
	meta_upgrades_changed.emit(meta_upgrades)
	save_progress()
	return true


## Сохраняет шестерёнки, мета-прокачку, рекорд волн и достижения через YandexSDK.
func save_progress() -> void:
	YandexSDK.save_data({
		"gears": gears,
		META_SAVE_KEY: meta_upgrades.duplicate(true),
		BEST_WAVE_SAVE_KEY: best_wave,
		ACHIEVEMENTS_SAVE_KEY: achievements.duplicate(true),
	})


## Обновляет рекорд пережитых волн; при новом рекорде сразу сохраняет прогресс.
func record_best_wave(wave: int) -> void:
	if wave <= best_wave:
		return
	best_wave = wave
	save_progress()


## Загружает сохранение (вызывать один раз при старте игры).
## На ПК колбэк вызывается синхронно, в браузере — асинхронно по завершении промиса Yandex SDK.
func load_progress() -> void:
	YandexSDK.load_data_async(_on_progress_loaded)


## Колбэк загрузки сохранения: применяет gears и meta_upgrades, обновляет UI через сигналы.
func _on_progress_loaded(data: Dictionary) -> void:
	# Пустые данные (сохранения нет / ошибка загрузки) — не сбрасываем текущий прогресс.
	if data.is_empty():
		return
	gears = int(data.get("gears", 0))
	best_wave = maxi(best_wave, int(data.get(BEST_WAVE_SAVE_KEY, 0)))
	var saved: Variant = data.get(META_SAVE_KEY, {})
	if saved is Dictionary:
		for key in META_UPGRADE_IDS:
			meta_upgrades[key] = int((saved as Dictionary).get(key, 0))
	var saved_achievements: Variant = data.get(ACHIEVEMENTS_SAVE_KEY, {})
	if saved_achievements is Dictionary:
		for info in ACHIEVEMENTS_INFO:
			var ach_id: String = str((info as Dictionary)["id"])
			achievements[ach_id] = bool((saved_achievements as Dictionary).get(ach_id, false))
	gears_changed.emit(gears)
	meta_upgrades_changed.emit(meta_upgrades)
	achievements_changed.emit(achievements)


## Значение модификатора по ключу (или default_value, если ключа нет).
func get_modifier(key: String, default_value: Variant = null) -> Variant:
	return modifiers.get(key, default_value)


## Модуль можно выдать только один раз; остальные карточки доступны всегда.
func is_upgrade_available(card_id: String) -> bool:
	match card_id:
		MODULE_GRENADE:
			return not bool(modifiers["has_grenade_module"])
		MODULE_DRONE:
			return not bool(modifiers["has_drone_module"])
		"incendiary_ammo":
			return not bool(modifiers["incendiary_ammo"])
		"scavenger_magnet":
			return not bool(modifiers["scavenger_magnet"])
		"campfire_shockwave":
			return not bool(modifiers["campfire_shockwave"])
		"double_hire":
			return not bool(modifiers["double_hire"])
		"sniper_accuracy":
			return not bool(modifiers["sniper_accuracy"])
		"supersonic_bullets":
			return not bool(modifiers["supersonic_bullets"])
		"fast_reload":
			return not bool(modifiers["fast_reload"])
		"armor_piercing":
			return not bool(modifiers["armor_piercing"])
		"ricochet":
			return not bool(modifiers["ricochet"])
		"critical_shot":
			return not bool(modifiers["critical_shot"])
		"vampirism":
			return not bool(modifiers["vampirism"])
		"cassette_grenade":
			return not bool(modifiers["cassette_grenade"])
		_:
			return true


## Применяет карточку улучшения. Возвращает false для неизвестного или уже взятого улучшения.
## Множители умножаются: 1.2 = +20% к текущему значению.
func apply_upgrade_card(card_id: String) -> bool:
	if not is_upgrade_available(card_id):
		return false
	match card_id:
		"turret_damage":
			modifiers["turret_damage_mult"] = float(modifiers["turret_damage_mult"]) * 1.2
		"barricade_hp":
			modifiers["barricade_hp_mult"] = float(modifiers["barricade_hp_mult"]) * 1.25
		"worker_speed":
			modifiers["worker_speed_mult"] = float(modifiers["worker_speed_mult"]) * 1.15
		"worker_capacity":
			modifiers["worker_capacity_bonus"] = int(modifiers["worker_capacity_bonus"]) + 2
		"player_speed":
			modifiers["player_speed_mult"] = float(modifiers["player_speed_mult"]) * 1.1
		"gather_bonus":
			modifiers["gather_yield_bonus"] = int(modifiers["gather_yield_bonus"]) + 1
		"salvage":
			# Разовая выдача ресурсов (не хранится в модификаторах).
			add_resource(RES_WOOD, 30)
			add_resource(RES_SCRAP, 15)
		MODULE_GRENADE:
			modifiers["has_grenade_module"] = true
		MODULE_DRONE:
			modifiers["has_drone_module"] = true
		"incendiary_ammo":
			# Пулемёт поджигает зомби (Turret/Bullet/Zombie).
			modifiers["incendiary_ammo"] = true
		"scavenger_magnet":
			# ×2 радиус добычи игрока (Player) и сбора шестерёнок (GearPickup).
			modifiers["scavenger_magnet"] = true
		"campfire_shockwave":
			# Костёр раз в 10 с отбрасывает зомби ударной волной (Campfire).
			modifiers["campfire_shockwave"] = true
		"double_hire":
			# Найм рабочих по 2 по цене одного (BuildZone).
			modifiers["double_hire"] = true
		"sniper_accuracy":
			# Разброс пуль героя −45%, дальность полёта +35% (Player/Bullet).
			modifiers["sniper_accuracy"] = true
		"supersonic_bullets":
			# Скорость пуль героя +45%, урон +10% (Player/Bullet).
			modifiers["supersonic_bullets"] = true
		"fast_reload":
			# Перезарядка всех пушек героя −20% (Player.get_weapon_fire_interval).
			modifiers["fast_reload"] = true
		"armor_piercing":
			# Пули героя пробивают +1 зомби насквозь (Bullet.pierce_left).
			modifiers["armor_piercing"] = true
		"ricochet":
			# 50% шанс отскока пули в соседнего зомби (Bullet).
			modifiers["ricochet"] = true
		"critical_shot":
			# 20% шанс урона ×2.5 с жёлтой цифрой (Bullet).
			modifiers["critical_shot"] = true
		"vampirism":
			# Убийство зомби лечит героя на +2 HP (Bullet -> Player.heal).
			modifiers["vampirism"] = true
		"cassette_grenade":
			# Граната при взрыве разбрасывает 3 мини-осколка (Player.throw_grenade).
			modifiers["cassette_grenade"] = true
		_:
			push_warning("GameManager.apply_upgrade_card(): неизвестная карточка '%s'." % card_id)
			return false
	upgrade_applied.emit(card_id)
	return true


## Проверка, хватает ли wood/scrap, без списания.
func has_resources(wood_cost: int, scrap_cost: int) -> bool:
	return wood >= wood_cost and scrap >= scrap_cost


func _ready() -> void:
	# YandexSDK должен стоять в автолоадах раньше GameManager (см. инструкцию).
	load_progress()
	# DayNightManager — следующий автолоад, подключаемся к нему отложенно.
	call_deferred("_bind_daynight_signals")


## Подписка на сигнал зачистки волны (пережитые ночи для мини-целей).
func _bind_daynight_signals() -> void:
	if not is_inside_tree():
		return
	if not DayNightManager.wave_cleared.is_connected(_on_wave_cleared):
		DayNightManager.wave_cleared.connect(_on_wave_cleared)


func _on_wave_cleared(_wave: int) -> void:
	record_wave_survived()


## Забег пережил ещё одну ночь (волна зачищена).
func record_wave_survived() -> void:
	run_waves_survived += 1
	_check_achievements()


## Забег построил/улучшил турель.
func record_turret_built() -> void:
	run_turrets_built += 1
	_check_achievements()


## Забег убил зомби.
func record_zombie_kill() -> void:
	run_zombies_killed += 1
	_check_achievements()


## Прогресс достижения в текущем забеге.
func get_achievement_progress(achievement_id: String) -> int:
	match achievement_id:
		ACH_WAVE_SURVIVOR:
			return run_waves_survived
		ACH_TURRET_BUILDER:
			return run_turrets_built
		ACH_ZOMBIE_SLAYER:
			return run_zombies_killed
		_:
			return 0


## Выполнено ли достижение (статус сохраняется между забегами).
func is_achievement_completed(achievement_id: String) -> bool:
	return bool(achievements.get(achievement_id, false))


## Проверяет все 3 цели: при достижении цели один раз выдаёт награду в шестерёнках,
## помечает выполнение и сохраняет прогресс.
func _check_achievements() -> void:
	var changed: bool = false
	for info in ACHIEVEMENTS_INFO:
		var data: Dictionary = info as Dictionary
		var ach_id: String = str(data["id"])
		if bool(achievements.get(ach_id, false)):
			continue
		var target: int = int(data["target"])
		if get_achievement_progress(ach_id) < target:
			continue
		achievements[ach_id] = true
		var reward: int = int(data["reward"])
		gears += reward
		gears_changed.emit(gears)
		changed = true
	if changed:
		achievements_changed.emit(achievements)
		save_progress()


## Сбрасывает флаг авто-старта и возвращает его значение (кнопка «Перезапустить»).
func consume_auto_start() -> bool:
	if not auto_start_run:
		return false
	auto_start_run = false
	return true


## Старт нового забега: обнуляет wood/scrap и применяет мета-бонусы (через reset_run_modifiers).
func start_new_run() -> void:
	wood = 0
	scrap = 0
	run_gears = 0
	run_waves_survived = 0
	run_turrets_built = 0
	run_zombies_killed = 0
	reset_hero_run_state()
	reset_run_modifiers()
	resources_changed.emit(wood, scrap)
	achievements_changed.emit(achievements)


## Полный сброс прогресса (новая игра / загрузка сейва).
func reset_resources() -> void:
	wood = 0
	scrap = 0
	gears = 0
	resources_changed.emit(wood, scrap)
	gears_changed.emit(gears)
