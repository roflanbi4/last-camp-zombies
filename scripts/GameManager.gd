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

## Ключи модулей (активные предметы из ящиков и карточек).
const MODULE_GRENADE: String = "grenade_module"
const MODULE_DRONE: String = "drone_module"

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
		_:
			push_warning("GameManager.apply_upgrade_card(): неизвестная карточка '%s'." % card_id)
			return false
	upgrade_applied.emit(card_id)
	return true


## Проверка, хватает ли wood/scrap, без списания.
func has_resources(wood_cost: int, scrap_cost: int) -> bool:
	return wood >= wood_cost and scrap >= scrap_cost


## Полный сброс прогресса (новая игра / загрузка сейва).
func reset_resources() -> void:
	wood = 0
	scrap = 0
	gears = 0
	resources_changed.emit(wood, scrap)
	gears_changed.emit(gears)
