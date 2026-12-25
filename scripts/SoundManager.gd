extends Node
## SoundManager — автолоад: реальные аудиофайлы из res://assets/sounds/ с запасной
## процедурной синтезацией (если файла нет).
##
## Для каждого звука (shoot, shotgun, rifle, chop, clank, flame, zap, build, gear,
## explosion, dash, shockwave, step, zombie_die) при старте ищется файл
## res://assets/sounds/<name>.ogg|.mp3|.wav (ResourceLoader.exists()):
## есть файл — грузится через load(); нет — синтезируется короткий 16-битный моно
## эффект в AudioStreamWAV (mix_rate = 22050 Гц).
## Длинный файл flame (~11 с) при play("flame") стартует не с тихого начала, а со
## случайного момента в середине (1.0..6.0 с, если длина потока > 7.0 с) — плотный
## выброс пламени сразу, — и обрезается до 0.45 с (CUT_DURATIONS): плавное затухание
## за последние CUT_FADE_TIME (0.15 с) и stop(), чтобы частые выстрелы огнемёта не
## наслаивались в гул.
## Если есть res://assets/sounds/campfire_loop.*, играет отдельный зацикленный плеер
## CampfireAmbience на шине Master с фоновой громкостью CAMPFIRE_AMBIENCE_DB (-23 дБ):
## треск костра звучит мягко и ненавязчиво на заднем плане.
## Звуки проигрываются через пул AudioStreamPlayer (round-robin), чтобы
## одновременные выстрелы не обрезали друг друга.
##
## Регистрация: Project Settings -> Globals -> Autoload -> "SoundManager"
## (res://scripts/SoundManager.gd). Файл-автолоад намеренно без class_name.
##
## Глобальное отключение звука при рекламе делает YandexSDK через
## AudioServer.set_bus_mute(0, true); play() в этом случае молчит и не трогает
## шину (не снимает mute).

## Частота дискретизации генерируемых звуков, Гц (ретро-качество, малый вес).
const MIX_RATE: int = 22050
## Размер пула плееров: сколько звуков может звучать одновременно.
const PLAYER_POOL_SIZE: int = 8
## Фиксированный seed генератора шума: звуки одинаковы между запусками.
const RNG_SEED: int = 20251223
## Шина Master (индекс 0) — её mute-ит YandexSDK на время рекламы.
const MASTER_BUS_INDEX: int = 0
## Общий ослабитель громкости всех звуков (дБ): мягче и не режет слух.
const MASTER_VOLUME_OFFSET_DB: float = -5.0
## Папка с реальными аудиофайлами (единые имена <name>.ogg/.mp3/.wav).
const SOUNDS_DIR: String = "res://assets/sounds/"
## Расширения, в порядке приоритета: .ogg, затем .mp3, затем .wav.
const SOUND_EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]
## Звук огнемёта и его «сочный» старт: если поток длиннее FLAME_START_MIN_LENGTH (7 с),
## плеер стартует со случайной позиции из FLAME_START_RANGE (1.0..6.0 с) — сразу
## плотный выброс пламени, а не тихое начало файла.
const FLAME_SOUND_NAME: String = "flame"
const FLAME_START_MIN_LENGTH: float = 7.0
const FLAME_START_RANGE: Vector2 = Vector2(1.0, 6.0)
## Длительность обрезки длинных лупов (сек): flame (~11 с) режется до 0.45 с.
const CUT_DURATIONS: Dictionary = {"flame": 0.45}
## Плавное затухание громкости в конце обрезки (сек).
const CUT_FADE_TIME: float = 0.15
## Насколько тише становится звук за время затухания (дБ, относительно старта).
const CUT_FADE_OFFSET_DB: float = -30.0
## Имя файла/плеера фонового треска костра и его фоновая громкость (дБ).
const CAMPFIRE_LOOP_NAME: String = "campfire_loop"
const CAMPFIRE_AMBIENCE_NAME: String = "CampfireAmbience"
const CAMPFIRE_AMBIENCE_DB: float = -23.0
## Позиционный звук (play_at): до HEAR_DISTANCE_MIN (120 px) от игрока звук
## играет в полную громкость, дальше плавно затухает до HEAR_DISTANCE_MIN_DB
## (-24 дБ) на HEAR_DISTANCE_MAX (650 px), а за пределами 650 px не играет вовсе.
const HEAR_DISTANCE_MIN: float = 120.0
const HEAR_DISTANCE_MAX: float = 650.0
const HEAR_DISTANCE_MIN_DB: float = -24.0
## Группа игрока (по ней play_at() считает дистанцию до источника звука).
const PLAYER_GROUP: String = "player"

## Металлические партиалы для звона (частоты, скорости затухания, амплитуды).
const CLANK_FREQS: Array[float] = [740.0, 1187.0, 1723.0, 2460.0]
const CLANK_DECAYS: Array[float] = [15.0, 21.0, 27.0, 36.0]
const CLANK_AMPS: Array[float] = [0.45, 0.32, 0.2, 0.1]

## Имена всех звуков (ключи словаря _streams).
## shoot — пистолет героя, shotgun — дробовик, rifle — автомат (очередь).
const SOUND_NAMES: Array[String] = ["shoot", "shotgun", "rifle", "chop", "clank", "flame", "zap", "build", "gear", "explosion", "dash", "shockwave", "step", "zombie_die", "zombie_groan"]

## Потоки звуков: реальный AudioStream из файла или процедурный AudioStreamWAV.
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Активные Tween'ы обрезки длинных звуков (ключ — AudioStreamPlayer из пула).
var _cut_tweens: Dictionary = {}
## Отдельный плеер фонового треска костра (создаётся, только если есть файл).
var _campfire_player: AudioStreamPlayer = null
## Ручной Mute игрока (ползунок громкости в окне паузы) — сохраняется при возврате фокуса.
var _manual_muted: bool = false
## Временное авто-глушение при потере фокуса окна/вкладки.
var _focus_muted: bool = false


func _ready() -> void:
	# Звук должен доживать хвост даже при короткой паузе дерева.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = RNG_SEED
	_build_streams()
	_build_player_pool()


# --- Публичный API ----------------------------------------------------------

## Проигрывает звук по имени. volume_db — громкость (дБ), pitch_variation —
## случайный разброс высоты тона (±доля), чтобы повторы не звучали одинаково.
## pitch_scale — базовый тон (1.0 — как в файле; например, 0.75 для боссов).
## Молчит, если шина Master замьючена (например, во время показа рекламы).
func play(sound_name: String, volume_db: float = 0.0, pitch_variation: float = 0.05, pitch_scale: float = 1.0) -> void:
	if is_master_muted():
		return
	var stream: AudioStream = _streams.get(sound_name, null) as AudioStream
	if stream == null:
		push_warning("SoundManager.play(): неизвестный звук '%s'." % sound_name)
		return
	if _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	# Прошлый Tween обрезки на этом плеере больше не актуален: иначе он оборвёт
	# (stop()) уже новый звук, запущенный в переиспользованный плеер.
	_kill_cut_tween(player)
	var final_volume_db: float = volume_db + MASTER_VOLUME_OFFSET_DB
	player.stream = stream
	player.volume_db = final_volume_db
	player.pitch_scale = maxf(pitch_scale, 0.01) * (1.0 + _rng.randf_range(-pitch_variation, pitch_variation))
	# Сочный старт огнемёта: длинный файл flame (~11 с) начинаем со случайного
	# момента в середине, чтобы сразу звучал плотный выброс пламени.
	if sound_name == FLAME_SOUND_NAME and stream.get_length() > FLAME_START_MIN_LENGTH:
		player.play(_rng.randf_range(FLAME_START_RANGE.x, FLAME_START_RANGE.y))
	else:
		player.play()
	_apply_cut_if_needed(sound_name, player, final_volume_db)


## Позиционный звук: громкость зависит от расстояния от игрока (группа "player")
## до мировой точки world_pos. Дальше HEAR_DISTANCE_MAX (650 px) звук не играет
## совсем; в пределах 120..650 px громкость плавно падает до -24 дБ; ближе
## 120 px звук играет в полную громкость. pitch_variation — разброс тона (±доля).
func play_at(sound_name: String, world_pos: Vector2, volume_db: float = 0.0, pitch_variation: float = 0.08) -> void:
	if is_master_muted():
		return
	var attenuation_db: float = 0.0
	if is_inside_tree():
		var player: Node = get_tree().get_first_node_in_group(PLAYER_GROUP)
		if player is Node2D:
			var dist: float = (player as Node2D).global_position.distance_to(world_pos)
			if dist > HEAR_DISTANCE_MAX:
				return
			if dist > HEAR_DISTANCE_MIN:
				var t: float = clampf((dist - HEAR_DISTANCE_MIN) / (HEAR_DISTANCE_MAX - HEAR_DISTANCE_MIN), 0.0, 1.0)
				attenuation_db = lerpf(0.0, HEAR_DISTANCE_MIN_DB, t)
	play(sound_name, volume_db + attenuation_db, pitch_variation)


## Есть ли звук с таким именем (для проверок/тестов).
func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)


## Поток по имени: реальный AudioStream из файла или процедурный AudioStreamWAV
## (null, если имени нет). Для проверок/тестов.
func get_stream(sound_name: String) -> AudioStream:
	return _streams.get(sound_name, null) as AudioStream


## Плеер фонового треска костра (null, если файла campfire_loop нет). Для проверок.
func get_campfire_ambience() -> AudioStreamPlayer:
	return _campfire_player


## Замьючена ли главная шина (звук отключён, например, рекламой).
func is_master_muted() -> bool:
	return AudioServer.is_bus_mute(MASTER_BUS_INDEX)


## Ручное вкл/выкл звука через шину Master (тот же механизм, что у YandexSDK).
func set_master_muted(muted: bool) -> void:
	set_manual_muted(muted)


## Ручной Mute игрока (синхронизирован с ползунком громкости в окне паузы):
## запоминается отдельно от фокус-глушения.
func set_manual_muted(muted: bool) -> void:
	_manual_muted = muted
	_apply_effective_mute()


## Переключает ручной Mute и возвращает новое состояние (true — звук выключен).
func toggle_manual_mute() -> bool:
	set_manual_muted(not _manual_muted)
	return _manual_muted


## Выключен ли звук вручную игроком.
func is_manual_muted() -> bool:
	return _manual_muted


## Авто-глушение при потере фокуса окна/вкладки. При возврате фокуса звук
## восстанавливается с учётом ручного Mute игрока.
func set_focus_muted(muted: bool) -> void:
	if _focus_muted == muted:
		return
	_focus_muted = muted
	_apply_effective_mute()


## Итоговый mute шины Master: ручной Mute ИЛИ авто-глушение по фокусу.
func _apply_effective_mute() -> void:
	AudioServer.set_bus_mute(MASTER_BUS_INDEX, _manual_muted or _focus_muted)


## Останавливает все звучащие эффекты (например, при переходе в меню).
func stop_all() -> void:
	for player in _players:
		player.stop()


# --- Пул плееров ------------------------------------------------------------

func _build_player_pool() -> void:
	for i in PLAYER_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Voice%d" % i
		player.bus = "Master"
		add_child(player)
		_players.append(player)


# --- Синтез звуков ----------------------------------------------------------

func _build_streams() -> void:
	_register_sound("shoot", _make_shoot)
	_register_sound("shotgun", _make_shotgun)
	_register_sound("rifle", _make_rifle)
	_register_sound("chop", _make_chop)
	_register_sound("clank", _make_clank)
	_register_sound("flame", _make_flame)
	_register_sound("zap", _make_zap)
	_register_sound("build", _make_build)
	_register_sound("gear", _make_gear)
	_register_sound("explosion", _make_explosion)
	_register_sound("dash", _make_dash)
	_register_sound("shockwave", _make_shockwave)
	_register_sound("step", _make_step)
	_register_sound("zombie_die", _make_zombie_die)
	_register_sound("zombie_groan", _make_zombie_groan)
	_build_campfire_ambience()


## Регистрирует звук: сначала пробует реальный файл из assets/sounds/,
## иначе вызывает процедурный генератор synth и кладёт результат в _streams.
func _register_sound(sound_name: String, synth: Callable) -> void:
	var real: AudioStream = _load_real_stream(sound_name)
	if real != null:
		_streams[sound_name] = real
		return
	var generated: AudioStreamWAV = synth.call() as AudioStreamWAV
	if generated != null:
		_streams[sound_name] = generated


## Ищет реальный файл res://assets/sounds/<name>.ogg|.mp3|.wav (в порядке
## SOUND_EXTENSIONS) и загружает его через load(). null — файла нет.
func _load_real_stream(sound_name: String) -> AudioStream:
	for ext in SOUND_EXTENSIONS:
		var path: String = SOUNDS_DIR + sound_name + "." + ext
		if not ResourceLoader.exists(path):
			continue
		var resource: Resource = load(path)
		if resource is AudioStream:
			return resource as AudioStream
	return null


## Создаёт фоновый зацикленный плеер треска костра, если файл campfire_loop есть.
func _build_campfire_ambience() -> void:
	if _campfire_player != null:
		return
	var stream: AudioStream = _load_real_stream(CAMPFIRE_LOOP_NAME)
	if stream == null:
		return
	_enable_loop(stream)
	_campfire_player = AudioStreamPlayer.new()
	_campfire_player.name = CAMPFIRE_AMBIENCE_NAME
	_campfire_player.bus = "Master"
	_campfire_player.volume_db = CAMPFIRE_AMBIENCE_DB
	_campfire_player.stream = stream
	add_child(_campfire_player)
	_campfire_player.play()


## Включает бесконечное зацикливание для потока любого поддерживаемого формата.
func _enable_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		# loop_end у AudioStreamWAV задаётся в кадрах (сэмплы одного канала).
		var frames: int = int(roundf(wav.get_length() * float(wav.mix_rate)))
		if frames > 0:
			wav.loop_begin = 0
			wav.loop_end = frames
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true


## Убивает активный Tween обрезки для плеера (если он ещё жив).
func _kill_cut_tween(player: AudioStreamPlayer) -> void:
	var tween: Tween = _cut_tweens.get(player, null) as Tween
	if tween != null and tween.is_valid():
		tween.kill()
	_cut_tweens.erase(player)


## Для длинных лупов (CUT_DURATIONS) запускает обрезку: держим громкость, затем
## плавно гасим за CUT_FADE_TIME (последние 0.15 с из 0.45 с) и вызываем stop().
func _apply_cut_if_needed(sound_name: String, player: AudioStreamPlayer, start_db: float) -> void:
	if not CUT_DURATIONS.has(sound_name):
		return
	var cut_time: float = float(CUT_DURATIONS[sound_name])
	var fade_time: float = minf(CUT_FADE_TIME, cut_time)
	var hold_time: float = maxf(cut_time - fade_time, 0.0)
	var tween: Tween = create_tween()
	tween.tween_interval(hold_time)
	tween.tween_property(player, "volume_db", start_db + CUT_FADE_OFFSET_DB, fade_time)
	tween.tween_callback(player.stop)
	_cut_tweens[player] = tween


## Пустой буфер нужной длительности (сек).
func _alloc(duration: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(int(ceil(duration * float(MIX_RATE))))
	samples.fill(0.0)
	return samples


## Белый шум в диапазоне -1..1 (детерминированный — из _rng).
func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


## Дешёвая треугольная волна: мягче синуса, «ретро»-тембр.
func _triangle(t: float, freq: float) -> float:
	return absf(fposmod(t * freq, 1.0) * 4.0 - 2.0) - 1.0


## Упаковка float-сэмплов (-1..1) в 16-битный моно WAV-поток.
func _make_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var value: float = clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(roundf(value * 32767.0)))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = bytes
	return stream


## Выстрел пулемёта: короткий шумовой щелчок + падающий по тону «удар».
func _make_shoot() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.12)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var crack: float = _noise() * exp(-t * 60.0) * 0.28
		var body: float = sin(TAU * (170.0 * exp(-t * 20.0)) * t) * exp(-t * 34.0) * 0.65
		samples[i] = crack + body
	return _make_stream(samples)


## Выстрел дробовика (fallback, если нет файла shotgun.*): низкий плотный «бум» ~0.38 с —
## падающий тон (~95 -> ~38 Гц), low-pass рокот пороховых газов и резкий щелчок атаки.
func _make_shotgun() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.38)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Тон «бума» плавно падает со 95 Гц к ~38 Гц (интегрируем фазу).
		var freq: float = 95.0 * exp(-t * 8.0) + 38.0
		phase += TAU * freq / float(MIX_RATE)
		var boom: float = sin(phase) * exp(-t * 12.0)
		lp += (_noise() - lp) * 0.09
		var rumble: float = lp * exp(-t * 14.0) * 2.2
		var crack: float = _noise() * exp(-t * 70.0) * 0.4
		samples[i] = clampf((boom * 0.9 + rumble + crack) * 0.6, -1.0, 1.0)
	return _make_stream(samples)


## Очередь автомата (fallback, если нет файла rifle.*): короткий сухой щелчок ~0.09 с —
## высокий резкий шум-«крак» и падающий тональный удар (~260 -> ~120 Гц).
func _make_rifle() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.09)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var crack: float = _noise() * exp(-t * 85.0) * 0.5
		var body: float = sin(TAU * (260.0 * exp(-t * 30.0) + 120.0) * t) * exp(-t * 46.0) * 0.6
		samples[i] = clampf(crack + body, -1.0, 1.0)
	return _make_stream(samples)


## Удар топора по дереву: низкий глухой «тук» + короткий треск щепы.
func _make_chop() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.15)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var thud: float = sin(TAU * (120.0 * exp(-t * 9.0) + 55.0) * t) * exp(-t * 24.0) * 0.8
		var click: float = _noise() * exp(-t * 110.0) * 0.5
		var crack: float = sin(TAU * 390.0 * t) * exp(-t * 60.0) * 0.3
		samples[i] = thud + click + crack
	return _make_stream(samples)


## Звон по металлу: негармонические партиалы с разным затуханием + щелчок.
func _make_clank() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.28)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var s: float = _noise() * exp(-t * 90.0) * 0.3
		for k in CLANK_FREQS.size():
			s += sin(TAU * CLANK_FREQS[k] * t) * exp(-t * CLANK_DECAYS[k]) * CLANK_AMPS[k]
		samples[i] = s
	return _make_stream(samples)


## Шипение огнемёта: низкочастотный отфильтрованный шум с «дыханием» и
## плавным появлением/затуханием.
func _make_flame() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.42)
	var lp: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		lp += (_noise() - lp) * 0.06
		var attack: float = clampf(t / 0.04, 0.0, 1.0)
		var release: float = clampf((0.42 - t) / 0.18, 0.0, 1.0)
		var wobble: float = 0.72 + 0.28 * sin(TAU * 17.0 * t)
		samples[i] = lp * attack * release * wobble * 1.4
	return _make_stream(samples)


## Разряд молнии: высокий падающий «жужжащий» тон + шипение, рваное гейтирование.
func _make_zap() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.22)
	var gate: float = 1.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Резкие провалы громкости примерно каждые 2 мс — треск разряда.
		if i % 48 == 0:
			gate = 1.0 if _rng.randf() < 0.72 else 0.25
		var env: float = exp(-t * 11.0)
		var buzz: float = _triangle(t, 900.0 - 3200.0 * t) * 0.45
		var hiss: float = _noise() * 0.22
		samples[i] = (buzz + hiss) * env * gate
	return _make_stream(samples)


## Постройка здания: глухой «стук» установки + два восходящих сигнала (C5 -> G5).
func _make_build() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.36)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var s: float = 0.0
		if t < 0.09:
			s = _triangle(t, 110.0) * exp(-t * 28.0) * 0.85
			s += _noise() * exp(-t * 80.0) * 0.3
		elif t < 0.20:
			var lt: float = t - 0.09
			s = _triangle(lt, 523.25) * exp(-lt * 9.0) * 0.42
		else:
			var lt2: float = t - 0.20
			s = _triangle(lt2, 783.99) * exp(-lt2 * 7.0) * 0.42
		samples[i] = s
	return _make_stream(samples)


## Взрыв гранаты: басовый «бум» с падающим тоном (~110 -> 32 Гц) + низкочастотный
## рокочущий шум (двойной low-pass) и короткий щелчок атаки. Длительность ~0.6 с.
## Выходная амплитуда ослаблена вдвое (* 0.5): мягкий плотный рокот без перегруза.
func _make_explosion() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.6)
	var lp: float = 0.0
	var lp2: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Тон «бума» плавно падает со 110 Гц к ~32 Гц (интегрируем фазу).
		var freq: float = 110.0 * exp(-t * 4.0) + 32.0
		phase += TAU * freq / float(MIX_RATE)
		var boom: float = sin(phase) * exp(-t * 5.0)
		# Двойной low-pass даёт низкочастотный рокот без резкого «песка».
		lp += (_noise() - lp) * 0.05
		lp2 += (lp - lp2) * 0.08
		var rumble: float = lp2 * exp(-t * 7.0) * 2.6
		var crack: float = _noise() * exp(-t * 80.0) * 0.35
		samples[i] = clampf((boom + rumble + crack) * 0.5, -1.0, 1.0)
	return _make_stream(samples)


## Рывок игрока (dash): короткий «свист ветра» ~0.16 с — отфильтрованный шум
## с плавной атакой/спадом и уходящим вверх свистящим тоном.
func _make_dash() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.16)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Низкочастотный шум-«порыв ветра».
		lp += (_noise() - lp) * 0.35
		# Свистящий тон, ползущий вверх ~900 -> ~1500 Гц (интегрируем фазу).
		var freq: float = 900.0 + 3800.0 * t
		phase += TAU * freq / float(MIX_RATE)
		var whistle: float = sin(phase) * 0.22
		# Огибающая: 0 -> 1 -> 0 за 0.16 с.
		var env: float = sin(PI * clampf(t / 0.16, 0.0, 1.0))
		samples[i] = clampf((lp * 1.15 + whistle) * env, -1.0, 1.0)
	return _make_stream(samples)


## Ударная волна костра (shockwave): низкочастотный энергетический «пульс» ~0.35 с —
## падающий тон (~150 -> ~40 Гц), низкочастотный рокот и щелчок атаки.
func _make_shockwave() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.35)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Тон «пульса» плавно падает со 150 Гц к ~40 Гц.
		var freq: float = 150.0 * exp(-t * 5.0) + 38.0
		phase += TAU * freq / float(MIX_RATE)
		var pulse: float = sin(phase) * exp(-t * 7.0)
		# Низкочастотный «воздух» ударной волны.
		lp += (_noise() - lp) * 0.06
		var air: float = lp * exp(-t * 9.0) * 1.8
		var click: float = _noise() * exp(-t * 90.0) * 0.25
		samples[i] = clampf(pulse * 0.85 + air + click, -1.0, 1.0)
	return _make_stream(samples)


## Подбор шестерёнки: два быстрых ярких «динь» (C6 -> G6).
func _make_gear() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.22)
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		var s: float = 0.0
		if t < 0.075:
			s = (_triangle(t, 1046.5) * 0.5 + sin(TAU * 1046.5 * t) * 0.5) * exp(-t * 14.0) * 0.45
		else:
			var lt: float = t - 0.075
			s = (_triangle(lt, 1568.0) * 0.5 + sin(TAU * 1568.0 * lt) * 0.5) * exp(-lt * 11.0) * 0.45
		samples[i] = s
	return _make_stream(samples)


## Шаг по земле (fallback, если нет файла step.*): мягкий низкий «топ» +
## короткий отфильтрованный шорох травы ~0.11 с, чтобы шаги не резали слух.
func _make_step() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.11)
	var lp: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Низкочастотный шорох подошвы (однополюсный low-pass по шуму).
		lp += (_noise() - lp) * 0.18
		var attack: float = clampf(t / 0.008, 0.0, 1.0)
		var thud: float = sin(TAU * (95.0 * exp(-t * 30.0) + 50.0) * t) * exp(-t * 42.0) * 0.5
		var scuff: float = lp * exp(-t * 38.0) * 0.9
		samples[i] = clampf((thud + scuff) * attack, -1.0, 1.0)
	return _make_stream(samples)


## Смерть зомби (fallback, если нет файла zombie_die.*): короткий низкий глухой
## хрип-шлепок ~0.25 с — падающий низкий «стон» (~115 -> ~55 Гц), приглушённый
## low-pass шум-«шлепок» и короткий щелчок атаки. Тихо и мягко, без резких пиков.
func _make_zombie_die() -> AudioStreamWAV:
	var samples: PackedFloat32Array = _alloc(0.25)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Низкий падающий «стон» (интегрируем фазу): ~115 Гц -> ~55 Гц.
		var freq: float = 115.0 * exp(-t * 4.0) + 55.0
		phase += TAU * freq / float(MIX_RATE)
		var groan: float = sin(phase) * exp(-t * 11.0) * 0.6
		# Глухой шлепок: однополюсный low-pass по шуму (мягкий, без «песка»).
		lp += (_noise() - lp) * 0.12
		var slap: float = lp * exp(-t * 26.0) * 1.1
		# Короткий щелчок атаки в самом начале.
		var click: float = _noise() * exp(-t * 120.0) * 0.25
		samples[i] = clampf(groan + slap + click, -1.0, 1.0)
	return _make_stream(samples)


## Рычание зомби (zombie_groan, fallback если нет файла zombie_groan.*): низкий
## утробный протяжный «р-р-р» ~0.7 с — падающий тон (~72 -> ~38 Гц) с дрожью
## (вибрато 5 Гц), второй гармоникой, «гортанной» треугольной волной и
## отфильтрованным низкочастотным дыханием-хрипом. Мягкая атака и спад.
func _make_zombie_groan() -> AudioStreamWAV:
	var duration: float = 0.7
	var samples: PackedFloat32Array = _alloc(duration)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in samples.size():
		var t: float = float(i) / float(MIX_RATE)
		# Дрожь голоса: ±6% к частоте (вибрато 5 Гц) даёт «рычащий» тембр.
		var wobble: float = 1.0 + 0.06 * sin(TAU * 5.0 * t)
		var freq: float = (72.0 * exp(-t * 1.6) + 38.0) * wobble
		phase += TAU * freq / float(MIX_RATE)
		var throat: float = sin(phase) * 0.55 + sin(phase * 2.0) * 0.16 + _triangle(t, freq * 0.5) * 0.16
		# Глухой утробный «хрип»: однополюсный low-pass по шуму, пульсирующий ~2.2 Гц.
		lp += (_noise() - lp) * 0.05
		var breath: float = lp * 0.9 * (0.6 + 0.4 * sin(TAU * 2.2 * t))
		var attack: float = clampf(t / 0.09, 0.0, 1.0)
		var release: float = clampf((duration - t) / 0.3, 0.0, 1.0)
		samples[i] = clampf((throat + breath) * attack * release * 0.85, -1.0, 1.0)
	return _make_stream(samples)

