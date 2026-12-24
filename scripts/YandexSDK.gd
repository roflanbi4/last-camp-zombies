extends Node
## YandexSDK — автолоад-обёртка над Яндекс Игры SDK (HTML5) с локальной заглушкой на ПК.
##
## В браузере (OS.has_feature("web")) вызывает window.ysdk через JavaScriptBridge.
## В редакторе / на ПК сохраняет данные в user://save.json и имитирует рекламу.
## Регистрация: Project Settings -> Globals -> Autoload -> "YandexSDK" (res://scripts/YandexSDK.gd).
## Файл-автолоад намеренно без class_name.

const SAVE_PATH: String = "user://save.json"
## Имя JS-объекта Яндекс SDK в window.
const JS_SDK_NAME: String = "ysdk"
## Длительность имитации рекламы на ПК, сек (для проверки пауз).
const DESKTOP_AD_DELAY: float = 0.5
## JS-загрузка сохранения: ysdk.getPlayer().then(p => p.getData()) -> колбэк на window.
## Значение d.save (строка JSON) передаётся в window.__godotSaveDataCallback; null — нет сейва/ошибка.
const JS_LOAD_DATA: String = "if (!window.ysdk || !window.ysdk.getPlayer) { window.__godotSaveDataCallback(null); } else { window.ysdk.getPlayer().then(p => p.getData()).then(d => { var v = (d && d.save !== undefined) ? d.save : d; var raw = (v == null) ? null : ((typeof v === 'string') ? v : JSON.stringify(v)); window.__godotSaveDataCallback(raw); }).catch(() => window.__godotSaveDataCallback(null)); }"

## Сигналы для подписчиков (показ рекламы начат / завершён).
signal ad_started
signal ad_finished(rewarded: bool)

var _is_web: bool = false
## Ссылки на JS-колбэки: без них сборщик мусора удалит их до вызова.
var _js_callbacks: Array = []
## Держим ссылку на JS-колбэк загрузки данных, чтобы GC его не удалил.
var _load_data_callback: JavaScriptObject = null
var _ad_running: bool = false
var _sound_was_muted: bool = false
## Флаг: LoadingAPI.ready() уже отправлен в этой сессии (обязателен один раз для модерации).
var _game_ready_sent: bool = false


func _ready() -> void:
	# SDK работает даже во время паузы рекламы.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_web = OS.has_feature("web") and JavaScriptBridge.get_interface(JS_SDK_NAME) != null


## Проверка: запущена ли игра в браузере с подключённым SDK.
func is_web_sdk() -> bool:
	return _is_web


## Сохраняет словарь. В браузере — Yandex Player data, иначе — user://save.json.
func save_data(data: Dictionary) -> void:
	if _is_web:
		var json_text: String = JSON.stringify(data)
		JavaScriptBridge.eval("window.ysdk && window.ysdk.getPlayer && window.ysdk.getPlayer().then(p => p.setData(%s, true));" % JSON.stringify({"save": json_text}))
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("YandexSDK.save_data(): не удалось открыть %s." % SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


## Загружает словарь синхронно (ПК). В браузере возвращает пусто — используй load_data_async().
func load_data() -> Dictionary:
	if _is_web:
		return {}
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


## Асинхронная загрузка сохранения. В вебе — через window.ysdk.getPlayer().then(p => p.getData()),
## результат передаётся в on_loaded(data: Dictionary) (пустой словарь — сейва нет / ошибка).
## На ПК (или без SDK) on_loaded вызывается сразу с результатом load_data().
func load_data_async(on_loaded: Callable) -> void:
	if not _is_web:
		if on_loaded.is_valid():
			on_loaded.call(load_data())
		return
	_load_data_callback = JavaScriptBridge.create_callback(_on_web_data_loaded.bind(on_loaded))
	var window_obj: JavaScriptObject = JavaScriptBridge.get_interface("window")
	window_obj.__godotSaveDataCallback = _load_data_callback
	JavaScriptBridge.eval(JS_LOAD_DATA)


## JS-колбэк загрузки: args[0] — строка JSON (или null). Парсим и передаём словарь в on_loaded.
func _on_web_data_loaded(args: Array, on_loaded: Callable) -> void:
	var data: Dictionary = {}
	if not args.is_empty() and args[0] != null:
		var parsed: Variant = JSON.parse_string(str(args[0]))
		if parsed is Dictionary:
			data = parsed as Dictionary
	if on_loaded.is_valid():
		on_loaded.call(data)


## Межстраничная реклама (между экранами). Пауза и выключение звука на время показа.
func show_fullscreen_ad() -> void:
	if _ad_running:
		return
	_begin_ad()
	if _is_web:
		var on_close: JavaScriptObject = JavaScriptBridge.create_callback(_on_web_ad_closed)
		_js_callbacks = [on_close]
		var callbacks: JavaScriptObject = JavaScriptBridge.create_object("Object")
		callbacks.onClose = on_close
		callbacks.onError = on_close
		var adv: JavaScriptObject = JavaScriptBridge.get_interface(JS_SDK_NAME).adv
		adv.showFullscreenAdv({"callbacks": callbacks})
		return
	await get_tree().create_timer(DESKTOP_AD_DELAY, true, false, true).timeout
	_end_ad(false)


## Реклама за вознаграждение. on_rewarded вызывается только после полного просмотра.
## На время показа дерево ставится на паузу и звук выключается; после закрытия всё возвращается.
func show_rewarded_ad(on_rewarded: Callable) -> void:
	if _ad_running:
		return
	_begin_ad()
	if _is_web:
		var reward_cb: JavaScriptObject = JavaScriptBridge.create_callback(_on_web_reward.bind(on_rewarded))
		var close_cb: JavaScriptObject = JavaScriptBridge.create_callback(_on_web_ad_closed)
		_js_callbacks = [reward_cb, close_cb]
		var callbacks: JavaScriptObject = JavaScriptBridge.create_object("Object")
		callbacks.onRewarded = reward_cb
		callbacks.onClose = close_cb
		callbacks.onError = close_cb
		var adv: JavaScriptObject = JavaScriptBridge.get_interface(JS_SDK_NAME).adv
		adv.showRewardedVideo({"callbacks": callbacks})
		return
	# Заглушка на ПК: считаем, что реклама досмотрена.
	await get_tree().create_timer(DESKTOP_AD_DELAY, true, false, true).timeout
	_end_ad(true)
	if on_rewarded.is_valid():
		on_rewarded.call()


## Обязательный вызов LoadingAPI.ready(): сообщает Яндексу, что игра загрузилась и
## показала главное меню. Вызывается один раз за сессию, только в браузере с SDK.
func game_ready() -> void:
	if _game_ready_sent:
		return
	if not OS.has_feature("web"):
		return
	if JavaScriptBridge.get_interface(JS_SDK_NAME) == null:
		return
	_game_ready_sent = true
	JavaScriptBridge.eval("window.ysdk && window.ysdk.features && window.ysdk.features.LoadingAPI && window.ysdk.features.LoadingAPI.ready && window.ysdk.features.LoadingAPI.ready();")


## Идёт ли сейчас показ рекламы (полноэкранной или за вознаграждение).
func is_ad_running() -> bool:
	return _ad_running


## Сообщает Яндексу, что геймплей готов (загрузка завершена).
func gameplay_ready() -> void:
	_call_gameplay_api("ready")


## Геймплей начался (игрок нажал «Играть»).
func gameplay_start() -> void:
	_call_gameplay_api("start")


## Геймплей остановлен (меню, пауза, поражение).
func gameplay_stop() -> void:
	_call_gameplay_api("stop")


# --- Внутреннее -------------------------------------------------------------

func _call_gameplay_api(action: String) -> void:
	if not _is_web:
		return
	JavaScriptBridge.eval("window.ysdk && window.ysdk.features && window.ysdk.features.GameplayAPI && window.ysdk.features.GameplayAPI.%s();" % action)


## Пауза дерева и выключение звука перед рекламой.
func _begin_ad() -> void:
	_ad_running = true
	_sound_was_muted = AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	get_tree().paused = true
	ad_started.emit()


## Возврат звука и паузы после рекламы (даже при ошибке показа).
func _end_ad(rewarded: bool) -> void:
	AudioServer.set_bus_mute(0, _sound_was_muted)
	get_tree().paused = false
	_ad_running = false
	_js_callbacks.clear()
	ad_finished.emit(rewarded)


func _on_web_reward(_args: Array, on_rewarded: Callable) -> void:
	if on_rewarded.is_valid():
		on_rewarded.call()


func _on_web_ad_closed(_args: Array) -> void:
	_end_ad(false)
