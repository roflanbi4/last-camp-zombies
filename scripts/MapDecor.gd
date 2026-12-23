class_name MapDecor
extends Node2D
## Случайный фон-декор карты: камни, сухие кусты и ржавые обломки.
##
## В _ready() раскидывает DECOR_COUNT спрайтов по кольцу от MIN_RADIUS до
## MAX_RADIUS вокруг центра лагеря (0, 0). Без коллизий и без логики,
## z_index = -10 (выше Ground с z = -100, ниже всех игровых объектов).
## Текстуры генерируются PixelArt MCP: prop_rock.png, prop_bush.png, prop_debris.png.

## Пути к спрайтам декора (32x32, прозрачный фон).
const TEXTURE_PATHS: Array[String] = [
	"res://assets/sprites/prop_rock.png",
	"res://assets/sprites/prop_bush.png",
	"res://assets/sprites/prop_debris.png",
]
## Сколько декоративных объектов разбросать по карте.
const DECOR_COUNT: int = 30
## Внутренний радиус кольца: за пределами центрального круга базы (> 230 px).
const MIN_RADIUS: float = 230.0
## Внешний радиус кольца: в пределах карты (Ground 4096x4096, запас до края).
const MAX_RADIUS: float = 900.0
## Разброс масштаба спрайта — чтобы одинаковые пропсы не выглядели клонами.
const MIN_SCALE: float = 0.8
const MAX_SCALE: float = 1.25
## Затемнение (0.82..1.0): декор чуть темнее игровых объектов — читается как фон.
const DARKEN_MIN: float = 0.82
const DARKEN_MAX: float = 1.0
## Слой отрисовки: под всеми игровыми объектами, над землёй (Ground z = -100).
const Z_INDEX: int = -10


func _ready() -> void:
	_spawn_decor()


## Загружает доступные текстуры и расставляет DECOR_COUNT спрайтов.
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
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	for _i in DECOR_COUNT:
		_spawn_one(textures, rng)


## Создаёт один декоративный Sprite2D со случайной текстурой, позицией,
## масштабом, оттенком и отражением по X.
func _spawn_one(textures: Array[Texture2D], rng: RandomNumberGenerator) -> void:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Decor"
	sprite.texture = textures[rng.randi_range(0, textures.size() - 1)]
	sprite.position = _random_position(rng)
	sprite.scale = Vector2.ONE * rng.randf_range(MIN_SCALE, MAX_SCALE)
	var shade: float = rng.randf_range(DARKEN_MIN, DARKEN_MAX)
	sprite.modulate = Color(shade, shade, shade, 1.0)
	sprite.flip_h = rng.randf() < 0.5
	sprite.z_index = Z_INDEX
	add_child(sprite)


## Случайная точка в кольце MIN_RADIUS..MAX_RADIUS от центра лагеря.
## sqrt от равномерного randf даёт равномерную плотность по площади кольца.
func _random_position(rng: RandomNumberGenerator) -> Vector2:
	var angle: float = rng.randf() * TAU
	var min_sq: float = MIN_RADIUS * MIN_RADIUS
	var max_sq: float = MAX_RADIUS * MAX_RADIUS
	var distance: float = sqrt(rng.randf_range(min_sq, max_sq))
	return Vector2.RIGHT.rotated(angle) * distance
