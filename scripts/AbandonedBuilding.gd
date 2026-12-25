class_name AbandonedBuilding
extends Node2D
## Заброшенная постройка (руины) на окраинах карты: разрушенный дом или бункер.
##
## Визуал рисуется полностью процедурно в _draw() (только draw_rect, без текстур
## и шейдеров — дружелюбно к Web/Яндекс.Играм). Габарит ~110x90 px, z_index = -35
## (выше земли и поляны Костра, ниже декора и всех игровых объектов).
## Логики нет: DayNightManager спавнит руины, ящик с лутом (LootCrate) и охрану
## (Zombie в режиме guard) рядом с ними.
## Группа: "abandoned_building" (добавляется в _ready).
## Пакет 5: «живая карта» — руины с лутом и охраной.

## Слой отрисовки: над землёй/поляной, под декором и игровыми объектами.
const Z_INDEX: int = -35
## Габарит руины, px (ширина x высота).
const SIZE: Vector2 = Vector2(110.0, 90.0)
## Количество вариантов постройки: 0 — разрушенный дом, 1 — бетонный бункер.
const VARIANT_HOUSE: int = 0
const VARIANT_BUNKER: int = 1
const VARIANT_COUNT: int = 2
## Группа всех руин на карте (для внешних систем/отладки).
const ABANDONED_BUILDING_GROUP: String = "abandoned_building"
## Локальное смещение ящика с лутом внутри фундамента (центр руины, чуть вниз).
const CRATE_ANCHOR: Vector2 = Vector2(0.0, 4.0)
## Радиус «пятна» руины (для проверки зазоров при расстановке), px.
const FOOTPRINT_RADIUS: float = 62.0

## Палитра пиксель-арта (тёмный бетон, кирпич, ржавый металл, мох).
const COLOR_OUTLINE: Color = Color(0.09, 0.09, 0.10, 0.95)
const COLOR_SLAB: Color = Color(0.28, 0.27, 0.26, 1.0)
const COLOR_FLOOR: Color = Color(0.20, 0.19, 0.18, 1.0)
const COLOR_FLOOR_TILE: Color = Color(0.15, 0.15, 0.14, 1.0)
const COLOR_WALL: Color = Color(0.42, 0.40, 0.37, 1.0)
const COLOR_WALL_HI: Color = Color(0.56, 0.53, 0.48, 1.0)
const COLOR_WALL_LO: Color = Color(0.27, 0.26, 0.24, 1.0)
const COLOR_BUNKER_WALL: Color = Color(0.37, 0.39, 0.40, 1.0)
const COLOR_BUNKER_HI: Color = Color(0.52, 0.55, 0.56, 1.0)
const COLOR_BUNKER_LO: Color = Color(0.23, 0.25, 0.26, 1.0)
const COLOR_BRICK: Color = Color(0.47, 0.32, 0.25, 1.0)
const COLOR_PLANK: Color = Color(0.36, 0.27, 0.17, 1.0)
const COLOR_METAL: Color = Color(0.35, 0.39, 0.43, 1.0)
const COLOR_METAL_HI: Color = Color(0.58, 0.63, 0.67, 1.0)
const COLOR_RUST: Color = Color(0.45, 0.27, 0.15, 0.9)
const COLOR_MOSS: Color = Color(0.32, 0.42, 0.21, 0.7)
const COLOR_DARK: Color = Color(0.07, 0.07, 0.08, 0.85)
const COLOR_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.28)

## --- Вариант 0: разрушенный дом (стены с проломами, 108x84) ------------------
## Прямоугольники стен в локальных координатах (центр руины = (0, 0)).
const HOUSE_WALLS: Array[Rect2] = [
	Rect2(-54.0, -42.0, 30.0, 10.0),
	Rect2(-10.0, -42.0, 22.0, 10.0),
	Rect2(26.0, -42.0, 28.0, 10.0),
	Rect2(-54.0, -42.0, 10.0, 30.0),
	Rect2(-54.0, 4.0, 10.0, 38.0),
	Rect2(44.0, -42.0, 10.0, 22.0),
	Rect2(44.0, -6.0, 10.0, 48.0),
	Rect2(-54.0, 32.0, 24.0, 10.0),
	Rect2(-14.0, 32.0, 18.0, 10.0),
	Rect2(22.0, 32.0, 32.0, 10.0),
]
## Обломки кирпича/досок вокруг проломов (статичные точки + случайные).
const HOUSE_RUBBLE: Array[Rect2] = [
	Rect2(-22.0, -36.0, 6.0, 4.0),
	Rect2(-14.0, -30.0, 4.0, 4.0),
	Rect2(-6.0, -38.0, 4.0, 4.0),
	Rect2(-48.0, -6.0, 4.0, 4.0),
	Rect2(-42.0, 2.0, 6.0, 4.0),
	Rect2(32.0, -12.0, 4.0, 4.0),
	Rect2(26.0, -4.0, 6.0, 4.0),
	Rect2(-12.0, 22.0, 4.0, 4.0),
	Rect2(14.0, 24.0, 6.0, 4.0),
	Rect2(34.0, 20.0, 4.0, 4.0),
]
## Упавшие доски/балки на полу дома (тонкие плашки).
const HOUSE_PLANKS: Array[Rect2] = [
	Rect2(-30.0, -14.0, 26.0, 4.0),
	Rect2(6.0, 6.0, 22.0, 4.0),
	Rect2(-18.0, 12.0, 4.0, 16.0),
]

## --- Вариант 1: бетонный бункер (толстые стены, металлическая дверь) ---------
const BUNKER_WALLS: Array[Rect2] = [
	Rect2(-54.0, -42.0, 108.0, 12.0),
	Rect2(-54.0, -42.0, 12.0, 84.0),
	Rect2(42.0, -42.0, 12.0, 34.0),
	Rect2(42.0, 8.0, 12.0, 34.0),
	Rect2(-54.0, 30.0, 26.0, 12.0),
	Rect2(-8.0, 30.0, 26.0, 12.0),
	Rect2(30.0, 30.0, 24.0, 12.0),
]
## Металлическая дверь-гермозатвор в южном проёме бункера.
const BUNKER_DOOR: Rect2 = Rect2(-26.0, 26.0, 18.0, 16.0)
## Вентиляционные щели на северной стене бункера.
const BUNKER_VENTS: Array[Rect2] = [
	Rect2(-30.0, -38.0, 12.0, 3.0),
	Rect2(-12.0, -38.0, 12.0, 3.0),
	Rect2(6.0, -38.0, 12.0, 3.0),
	Rect2(24.0, -38.0, 12.0, 3.0),
]
## Ржавые рёбра жёсткости на стенах бункера.
const BUNKER_RIBS: Array[Rect2] = [
	Rect2(-54.0, -16.0, 12.0, 4.0),
	Rect2(-54.0, 8.0, 12.0, 4.0),
	Rect2(42.0, -20.0, 12.0, 4.0),
	Rect2(42.0, 18.0, 12.0, 4.0),
	Rect2(18.0, -42.0, 4.0, 12.0),
	Rect2(-46.0, 30.0, 4.0, 12.0),
]

## Вариант постройки (0 — дом, 1 — бункер). Задаётся через setup() до add_child.
var variant: int = VARIANT_HOUSE
## Сид процедурных деталей (трещины, мох, случайные обломки).
var _detail_seed: int = 0


func _ready() -> void:
	z_index = Z_INDEX
	add_to_group(ABANDONED_BUILDING_GROUP)
	if _detail_seed == 0:
		_detail_seed = int(absf(global_position.x * 31.0 + global_position.y * 17.0)) + 1
	queue_redraw()


## Программная настройка руины перед добавлением в сцену (вызывает DayNightManager):
## вариант постройки (0 — дом, 1 — бункер) и сид процедурных деталей.
func setup(p_variant: int, p_seed: int = 0) -> void:
	variant = clampi(p_variant, 0, VARIANT_COUNT - 1)
	_detail_seed = p_seed if p_seed != 0 else randi()
	if is_inside_tree():
		queue_redraw()


## Локальная точка, где лежит ящик с лутом (центр фундамента).
func get_crate_anchor() -> Vector2:
	return CRATE_ANCHOR


## Радиус пятна руины для проверки зазоров при расстановке на карте.
func get_footprint_radius() -> float:
	return FOOTPRINT_RADIUS


## Отрисовка: тень -> фундамент -> пол -> стены -> детали (трещины, мох, обломки).
func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _detail_seed
	_draw_shadow()
	if variant == VARIANT_BUNKER:
		_draw_bunker(rng)
	else:
		_draw_house(rng)


## Мягкая контактная тень под фундаментом (тёмный прямоугольник со смещением вниз).
func _draw_shadow() -> void:
	draw_rect(Rect2(-56.0, 32.0, 112.0, 14.0), COLOR_SHADOW, true)


## Общий фундамент: тёмная плита с контуром и внутренний пол с плиткой.
func _draw_slab_and_floor(floor_color: Color, tile_color: Color, rng: RandomNumberGenerator) -> void:
	var slab: Rect2 = Rect2(-54.0, -42.0, 108.0, 84.0)
	draw_rect(slab, COLOR_OUTLINE, true)
	draw_rect(slab.grow(-2.0), COLOR_SLAB, true)
	var floor_rect: Rect2 = Rect2(-42.0, -30.0, 84.0, 60.0)
	draw_rect(floor_rect, floor_color, true)
	# Швы плитки пола (сетка 14 px) — читаемый «пиксельный» пол.
	var gx: float = floor_rect.position.x + 14.0
	while gx < floor_rect.end.x - 2.0:
		draw_rect(Rect2(gx, floor_rect.position.y, 1.0, floor_rect.size.y), tile_color, true)
		gx += 14.0
	var gy: float = floor_rect.position.y + 14.0
	while gy < floor_rect.end.y - 2.0:
		draw_rect(Rect2(floor_rect.position.x, gy, floor_rect.size.x, 1.0), tile_color, true)
		gy += 14.0
	# Пара случайных трещин на полу (выровнены по пиксельной сетке 4 px).
	for _i in 3:
		var cx: float = floor_rect.position.x + rng.randf_range(6.0, floor_rect.size.x - 18.0)
		var cy: float = floor_rect.position.y + rng.randf_range(6.0, floor_rect.size.y - 8.0)
		draw_rect(Rect2(floor(cx / 4.0) * 4.0, floor(cy / 4.0) * 4.0, rng.randf_range(8.0, 18.0), 2.0), COLOR_DARK, true)


## Один блок стены: контур, тело, светлый верхний кант, тень и швы кладки.
func _draw_wall_block(rect: Rect2, wall_color: Color, hi_color: Color, lo_color: Color) -> void:
	draw_rect(rect, COLOR_OUTLINE, true)
	var inner: Rect2 = rect.grow(-1.0)
	draw_rect(inner, wall_color, true)
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 2.0), hi_color, true)
	draw_rect(Rect2(inner.position.x, inner.end.y - 2.0, inner.size.x, 2.0), lo_color, true)
	# Горизонтальные швы кладки с шагом 6 px (для тонких стен — один-два шва).
	var seam_y: float = inner.position.y + 6.0
	while seam_y < inner.end.y - 3.0:
		draw_rect(Rect2(inner.position.x, seam_y, inner.size.x, 1.0), lo_color, true)
		seam_y += 6.0


## Кусок обломков (кирпич/доска): тёмный контур + цветная середина + блик.
func _draw_debris(rect: Rect2, color: Color) -> void:
	draw_rect(rect.grow(1.0), COLOR_OUTLINE, true)
	draw_rect(rect, color, true)
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), color.lightened(0.25), true)


## Пучки мха/травы у стен: несколько оливковых пиксельных штрихов.
func _draw_moss(rng: RandomNumberGenerator, count: int) -> void:
	for _i in count:
		var mx: float = floor(rng.randf_range(-52.0, 48.0) / 4.0) * 4.0
		var my: float = floor(rng.randf_range(-42.0, 38.0) / 4.0) * 4.0
		draw_rect(Rect2(mx, my, 6.0, 3.0), COLOR_MOSS, true)
		if rng.randf() < 0.5:
			draw_rect(Rect2(mx + 2.0, my - 3.0, 3.0, 3.0), COLOR_MOSS, true)


## Вариант 0 — разрушенный дом: кирпичные стены с проломами, доски и обломки.
func _draw_house(rng: RandomNumberGenerator) -> void:
	_draw_slab_and_floor(COLOR_FLOOR, COLOR_FLOOR_TILE, rng)
	# Упавшие доски/балки на полу.
	for plank in HOUSE_PLANKS:
		_draw_debris(plank, COLOR_PLANK)
	# Стены с проломами.
	for wall in HOUSE_WALLS:
		_draw_wall_block(wall, COLOR_WALL, COLOR_WALL_HI, COLOR_WALL_LO)
	# Тёмный провал дверного проёма в южной стене.
	draw_rect(Rect2(-20.0, 32.0, 16.0, 10.0), COLOR_DARK, true)
	# Кирпичные обломки у проломов.
	for piece in HOUSE_RUBBLE:
		_draw_debris(piece, COLOR_BRICK)
	# Случайные мелкие кирпичи и щепки рядом с проломами.
	for _i in 5:
		var rx: float = floor(rng.randf_range(-48.0, 44.0) / 4.0) * 4.0
		var ry: float = floor(rng.randf_range(-38.0, 34.0) / 4.0) * 4.0
		_draw_debris(Rect2(rx, ry, 4.0, 3.0), COLOR_BRICK if rng.randf() < 0.7 else COLOR_PLANK)
	_draw_moss(rng, 4)


## Вариант 1 — бетонный бункер: толстые стены, гермодверь, вентиляция, ржавчина.
func _draw_bunker(rng: RandomNumberGenerator) -> void:
	_draw_slab_and_floor(COLOR_FLOOR, COLOR_FLOOR_TILE, rng)
	# Бетонные стены с рёбрами жёсткости.
	for wall in BUNKER_WALLS:
		_draw_wall_block(wall, COLOR_BUNKER_WALL, COLOR_BUNKER_HI, COLOR_BUNKER_LO)
	for rib in BUNKER_RIBS:
		draw_rect(rib, COLOR_METAL, true)
		draw_rect(Rect2(rib.position.x, rib.position.y, rib.size.x, 1.0), COLOR_METAL_HI, true)
	# Вентиляционные щели.
	for vent in BUNKER_VENTS:
		draw_rect(vent, COLOR_DARK, true)
		draw_rect(Rect2(vent.position.x, vent.position.y - 1.0, vent.size.x, 1.0), COLOR_BUNKER_HI, true)
	# Металлическая дверь-гермозатвор (приоткрыта, за ней темнота).
	draw_rect(Rect2(-26.0, 26.0, 18.0, 16.0), COLOR_DARK, true)
	_draw_debris(BUNKER_DOOR, COLOR_METAL)
	draw_rect(Rect2(BUNKER_DOOR.position.x + 2.0, BUNKER_DOOR.position.y + 2.0, 3.0, BUNKER_DOOR.size.y - 4.0), COLOR_METAL_HI, true)
	draw_rect(Rect2(BUNKER_DOOR.end.x - 5.0, BUNKER_DOOR.position.y + 5.0, 2.0, 4.0), COLOR_RUST, true)
	# Ржавые потёки и случайные обломки бетона.
	for _i in 4:
		var rx: float = floor(rng.randf_range(-46.0, 40.0) / 4.0) * 4.0
		var ry: float = floor(rng.randf_range(-34.0, 30.0) / 4.0) * 4.0
		_draw_debris(Rect2(rx, ry, 4.0, 4.0), COLOR_SLAB if rng.randf() < 0.6 else COLOR_METAL)
	for _i in 3:
		var sx: float = floor(rng.randf_range(-48.0, 44.0) / 4.0) * 4.0
		draw_rect(Rect2(sx, rng.randf_range(-30.0, 26.0), 2.0, rng.randf_range(6.0, 14.0)), COLOR_RUST, true)
	_draw_moss(rng, 2)
