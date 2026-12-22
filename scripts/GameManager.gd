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
