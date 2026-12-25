extends Node
## SoundManager — автолоад с процедурными ретро-звуками (без внешних аудиофайлов).
##
## При старте синтезирует короткие 16-битные моно-эффекты в AudioStreamWAV
## (mix_rate = 22050 Гц): выстрел пулемёта, удар топора по дереву, звон по
## металлу, шипение огнемёта, разряд молнии, постройка здания, подбор шестерёнки,
## рывок игрока (dash) и ударная волна костра (shockwave).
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

## Металлические партиалы для звона (частоты, скорости затухания, амплитуды).
const CLANK_FREQS: Array[float] = [740.0, 1187.0, 1723.0, 2460.0]
const CLANK_DECAYS: Array[float] = [15.0, 21.0, 27.0, 36.0]
const CLANK_AMPS: Array[float] = [0.45, 0.32, 0.2, 0.1]

## Имена всех звуков (ключи словаря _streams).
const SOUND_NAMES: Array[String] = ["shoot", "chop", "clank", "flame", "zap", "build", "gear", "explosion", "dash", "shockwave"]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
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
## Молчит, если шина Master замьючена (например, во время показа рекламы).
func play(sound_name: String, volume_db: float = 0.0, pitch_variation: float = 0.05) -> void:
	if is_master_muted():
		return
	var stream: AudioStreamWAV = _streams.get(sound_name, null) as AudioStreamWAV
	if stream == null:
		push_warning("SoundManager.play(): неизвестный звук '%s'." % sound_name)
		return
	if _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db + MASTER_VOLUME_OFFSET_DB
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_variation, pitch_variation)
	player.play()


## Есть ли звук с таким именем (для проверок/тестов).
func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)


## Синтезированный поток по имени (null, если имени нет). Для проверок/тестов.
func get_stream(sound_name: String) -> AudioStreamWAV:
	return _streams.get(sound_name, null) as AudioStreamWAV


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
	_streams["shoot"] = _make_shoot()
	_streams["chop"] = _make_chop()
	_streams["clank"] = _make_clank()
	_streams["flame"] = _make_flame()
	_streams["zap"] = _make_zap()
	_streams["build"] = _make_build()
	_streams["gear"] = _make_gear()
	_streams["explosion"] = _make_explosion()
	_streams["dash"] = _make_dash()
	_streams["shockwave"] = _make_shockwave()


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
		samples[i] = clampf(boom + rumble + crack, -1.0, 1.0)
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

