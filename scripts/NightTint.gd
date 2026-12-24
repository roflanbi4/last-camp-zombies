extends CanvasModulate
## NightTint — ночное тонирование карты через CanvasModulate.
##
## Днём карта без изменений (белый цвет), в сумерки плавно уходит в холодный
## сине-серый, ночью — в тёмно-синий. На фоне затемнения ярко читаются костёр
## (PointLight2D-ореол), пули, огнемёт и молнии.
##
## Вешается на узел CanvasModulate в Main.tscn. Слушает сигналы автолоада
## DayNightManager и плавно меняет color через Tween (без шейдеров).

const DAY_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const DUSK_COLOR: Color = Color(0.58, 0.58, 0.80, 1.0)
## Ночной фильтр чуть светлее: тёмно-синий с меньшим содержанием синего,
## чтобы по краям экрана читались подступающие зомби.
const NIGHT_COLOR: Color = Color(0.26, 0.30, 0.44, 1.0)
## Длительность плавного перехода цвета, сек.
const DUSK_TRANSITION_TIME: float = 1.5
const NIGHT_TRANSITION_TIME: float = 1.2
const DAY_TRANSITION_TIME: float = 2.0

var _tint_tween: Tween = null


func _ready() -> void:
	color = DAY_COLOR
	if DayNightManager != null:
		DayNightManager.day_started.connect(_on_day_started)
		DayNightManager.dusk_started.connect(_on_dusk_started)
		DayNightManager.night_started.connect(_on_night_started)


func _on_day_started(_wave: int) -> void:
	_tint_to(DAY_COLOR, DAY_TRANSITION_TIME)


func _on_dusk_started(_wave: int) -> void:
	_tint_to(DUSK_COLOR, DUSK_TRANSITION_TIME)


func _on_night_started(_wave: int) -> void:
	_tint_to(NIGHT_COLOR, NIGHT_TRANSITION_TIME)


## Плавно переводит color к target за duration секунд (перезапускает Tween).
func _tint_to(target: Color, duration: float) -> void:
	if not is_inside_tree():
		color = target
		return
	if _tint_tween != null and _tint_tween.is_valid():
		_tint_tween.kill()
	_tint_tween = create_tween()
	_tint_tween.tween_property(self, "color", target, duration)
