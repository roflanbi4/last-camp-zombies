class_name MapDecor
extends Node2D
## Случайный фон-декор карты: пятна земли, камни, сухие кусты и ржавые обломки.
##
## В _ready() раскидывает GROUND_DETAIL_COUNT полупрозрачных деталей земли
## (пятна, трещины, пучки травы) на z_index = -90, затем DECOR_COUNT спрайтов
## по кольцу от MIN_RADIUS до MAX_RADIUS вокруг центра лагеря (0, 0).
## Без коллизий и без логики, z_index = -10 (выше Ground с z = -100, ниже всех
## игровых объектов). Каждому декоративному объекту добавлена контактная тень
## Polygon2D снизу.
## Текстуры генерируются PixelArt MCP: prop_rock.png, prop_bush.png, prop_debris.png.

## Пути к спрайтам декора (32x32, прозрачный фон).
const TEXTURE_PATHS: Array[String] = [
	"res://assets/sprites/prop_rock.png",
	"res://assets/sprites/prop_bush.png",
	"res://assets/sprites/prop_debris.png",
]
## Сколько декоративных объектов разбросать по карте.
const DECOR_COUNT: int = 45
## Внутренний радиус кольца: за пределами центрального круга базы (> 230 px).
const MIN_RADIUS: float = 230.0
## Внешний радиус кольца: в пределах карты (Ground 4096x4096, запас до края).
const MAX_RADIUS: float = 900.0
## Разброс масштаба спрайта — чтобы одинаковые пропсы не выглядели клонами.
const MIN_SCALE: float = 0.65
const MAX_SCALE: float = 0.88
## Затемнение (0.72 uniform): декор уходит на задний план, не путается с металлоломом.
const DARKEN_MIN: float = 0.55
const DARKEN_MAX: float = 0.55
## Слой отрисовки: под всеми игровыми объектами, над землёй (Ground z = -100).
const Z_INDEX: int = -10
## Контактная тень под декором: тёмный овал у основания (z относительно Z_INDEX).
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.30)
const SHADOW_Z_INDEX: int = -1
const SHADOW_OVAL_WIDTH: float = 20.0
const SHADOW_OVAL_HEIGHT: float = 7.0
const SHADOW_OFFSET_Y: float = 12.0
const SHADOW_SEGMENTS: int = 10

## Вариативность земли: 25 полупрозрачных пятен / трещин / пучков травы.
const GROUND_DETAIL_COUNT: int = 25
const GROUND_DETAIL_Z_INDEX: int = -90
const GROUND_DETAIL_MIN_RADIUS: float = 40.0
const GROUND_DETAIL_MAX_RADIUS: float = 1000.0
## Виды деталей земли (случайный выбор на каждую из GROUND_DETAIL_COUNT точек).
const DETAIL_PATCH: int = 0
const DETAIL_CRACK: int = 1
const DETAIL_GRASS: int = 2
## Пятна земли: органичные овалы с мягкой прозрачностью (тёмный/светлый грунт, олива).
const PATCH_COLORS: Array[Color] = [
	Color(0.20, 0.16, 0.10, 0.16),
	Color(0.30, 0.26, 0.16, 0.14),
	Color(0.16, 0.15, 0.09, 0.18),
	Color(0.24, 0.26, 0.16, 0.14),
]
const PATCH_RADIUS_MIN: float = 16.0
const PATCH_RADIUS_MAX: float = 42.0
const PATCH_SEGMENTS: int = 12
## Трещины: тонкие тёмные ломаные линии.
const CRACK_COLOR: Color = Color(0.08, 0.07, 0.05, 0.38)
const CRACK_WIDTH: float = 2.0
const CRACK_LENGTH_MIN: float = 18.0
const CRACK_LENGTH_MAX: float = 44.0
const CRACK_SEGMENTS: int = 4
## Пучки травы: несколько травинок-линий оливково-зелёного цвета.
const GRASS_COLORS: Array[Color] = [
	Color(0.32, 0.45, 0.20, 0.55),
	Color(0.40, 0.48, 0.22, 0.50),
	Color(0.26, 0.38, 0.18, 0.55),
]
const GRASS_BLADES_MIN: int = 3
const GRASS_BLADES_MAX: int = 5
const GRASS_BLADE_LENGTH_MIN: float = 5.0
const GRASS_BLADE_LENGTH_MAX: float = 11.0
const GRASS_BLADE_WIDTH: float = 2.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_spawn_ground_details()
	_spawn_decor()


## Загружает доступные текстуры и расставляет DECOR_COUNT спрайтов с тенями.
func _spawn_decor() -> void:
	var textures: Array[Texture2D] = []
	for path in TEXTURE_PATHS:
		var texture: Texture2D = load(path) as Texture2D
		if texture != null:
			textures.append(texture)
		else:
			push_warning("MapDecor: не удалось загрузить текстуру '%s'." % path)
	if textures.is_empty():
		return
	for _i in DECOR_COUNT:
		_spawn_one(textures)


## Создаёт один декоративный объект: держатель с контактной тенью и Sprite2D.
## Тень — Polygon2D-овал под основанием (дочерний z = -1 => рисуется под спрайтом).
func _spawn_one(textures: Array[Texture2D]) -> void:
	var holder: Node2D = Node2D.new()
	holder.name = "Decor"
	holder.position = _random_ring_position(MIN_RADIUS, MAX_RADIUS)
	holder.z_index = Z_INDEX
	var scale_factor: float = _rng.randf_range(MIN_SCALE, MAX_SCALE)
	var shadow: Polygon2D = Polygon2D.new()
	shadow.name = "Shadow"
	shadow.z_index = SHADOW_Z_INDEX
	shadow.color = SHADOW_COLOR
	shadow.polygon = _make_shadow_oval(SHADOW_OVAL_WIDTH, SHADOW_OVAL_HEIGHT)
	shadow.position = Vector2(0.0, SHADOW_OFFSET_Y)
	shadow.scale = Vector2.ONE * scale_factor
	holder.add_child(shadow)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = textures[_rng.randi_range(0, textures.size() - 1)]
	sprite.scale = Vector2.ONE * scale_factor
	sprite.modulate = Color(0.55, 0.55, 0.60, 0.72)
	sprite.flip_h = _rng.randf() < 0.5
	holder.add_child(sprite)
	add_child(holder)


## Раскидывает по карте GROUND_DETAIL_COUNT полупрозрачных деталей земли
## (пятна, трещины, пучки травы) на z_index = -90 — над землёй, под объектами.
func _spawn_ground_details() -> void:
	for _i in GROUND_DETAIL_COUNT:
		var kind: int = _rng.randi_range(DETAIL_PATCH, DETAIL_GRASS)
		var detail: Node2D = null
		match kind:
			DETAIL_CRACK:
				detail = _make_crack()
			DETAIL_GRASS:
				detail = _make_grass_tuft()
			_:
				detail = _make_patch()
		if detail == null:
			continue
		detail.position = _random_ring_position(GROUND_DETAIL_MIN_RADIUS, GROUND_DETAIL_MAX_RADIUS)
		detail.rotation = _rng.randf() * TAU
		detail.z_index = GROUND_DETAIL_Z_INDEX
		add_child(detail)


## Пятно земли: органичный полупрозрачный овал (Polygon2D) с неровным краем.
func _make_patch() -> Polygon2D:
	var patch: Polygon2D = Polygon2D.new()
	patch.name = "GroundPatch"
	patch.color = PATCH_COLORS[_rng.randi_range(0, PATCH_COLORS.size() - 1)]
	var rx: float = _rng.randf_range(PATCH_RADIUS_MIN, PATCH_RADIUS_MAX)
	var ry: float = rx * _rng.randf_range(0.55, 0.85)
	var points: PackedVector2Array = PackedVector2Array()
	for i in PATCH_SEGMENTS:
		var angle: float = TAU * float(i) / float(PATCH_SEGMENTS)
		var wobble: float = 1.0 + sin(angle * 3.0 + float(i)) * 0.15
		points.append(Vector2(cos(angle) * rx * wobble, sin(angle) * ry * wobble))
	patch.polygon = points
	return patch


## Трещина на земле: ломаная линия (Line2D) с полупрозрачным тёмным цветом.
func _make_crack() -> Line2D:
	var crack: Line2D = Line2D.new()
	crack.name = "GroundCrack"
	crack.width = CRACK_WIDTH
	crack.default_color = CRACK_COLOR
	var length: float = _rng.randf_range(CRACK_LENGTH_MIN, CRACK_LENGTH_MAX)
	var step: float = length / float(CRACK_SEGMENTS)
	var points: PackedVector2Array = PackedVector2Array()
	var y_offset: float = 0.0
	for i in CRACK_SEGMENTS + 1:
		points.append(Vector2(step * float(i), y_offset))
		y_offset += _rng.randf_range(-4.0, 4.0)
	crack.points = points
	return crack


## Пучок травы: несколько тонких травинок (Line2D), расходящихся веером.
func _make_grass_tuft() -> Node2D:
	var tuft: Node2D = Node2D.new()
	tuft.name = "GrassTuft"
	var blades: int = _rng.randi_range(GRASS_BLADES_MIN, GRASS_BLADES_MAX)
	for i in blades:
		var blade: Line2D = Line2D.new()
		blade.name = "Blade"
		blade.width = GRASS_BLADE_WIDTH
		blade.default_color = GRASS_COLORS[_rng.randi_range(0, GRASS_COLORS.size() - 1)]
		var lean: float = lerpf(-0.45, 0.45, float(i) / float(maxi(blades - 1, 1)))
		var length: float = _rng.randf_range(GRASS_BLADE_LENGTH_MIN, GRASS_BLADE_LENGTH_MAX)
		blade.points = PackedVector2Array([Vector2.ZERO, Vector2(lean * length, -length)])
		tuft.add_child(blade)
	return tuft


## Случайная точка в кольце min_radius..max_radius от центра лагеря.
## sqrt от равномерного randf даёт равномерную плотность по площади кольца.
func _random_ring_position(min_radius: float, max_radius: float) -> Vector2:
	var angle: float = _rng.randf() * TAU
	var min_sq: float = min_radius * min_radius
	var max_sq: float = max_radius * max_radius
	var distance: float = sqrt(_rng.randf_range(min_sq, max_sq))
	return Vector2.RIGHT.rotated(angle) * distance


## Точки овала шириной width и высотой height для контактной тени.
func _make_shadow_oval(width: float, height: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i in SHADOW_SEGMENTS:
		var angle: float = TAU * float(i) / float(SHADOW_SEGMENTS)
		points.append(Vector2(cos(angle), sin(angle)) * Vector2(width * 0.5, height * 0.5))
	return points
