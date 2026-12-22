extends SceneTree
## Консольный smoke-тест (без UI): добыча ресурса, постройка через BuildZone,
## убийство зомби автострельбой игрока и турелью.
##
## Важно: скрипт намеренно НЕ использует типы игровых классов (Player, Zombie и т.д.)
## в объявлениях переменных. Иначе Godot компилирует их до регистрации автолоадов
## и падает с "Identifier not found: GameManager".
##
## Запуск (код выхода 0 = все проверки пройдены, 1 = есть провалы):
##   Godot_v4.7.2-stable_win64_console.exe --headless --path <проект> -s res://tests/smoke_test.gd

const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const ZOMBIE_SCENE_PATH: String = "res://scenes/Zombie.tscn"
const TURRET_SCENE_PATH: String = "res://scenes/MachineGunTurret.tscn"
const BARRICADE_SCENE_PATH: String = "res://scenes/Barricade.tscn"
## Лимит кадров на одну проверку (60 FPS => 600 кадров = 10 сек).
const STAGE_TIMEOUT_FRAMES: int = 600

enum Stage { SETUP, GATHER, BUILD, KILL_PLAYER, KILL_TURRET, DONE }

var _stage: int = Stage.SETUP
var _stage_frames: int = 0
var _main: Node = null
var _player: Node2D = null
var _resource_node: Node2D = null
var _build_zone: Area2D = null
var _zombie: Node2D = null
var _gm: Node = null
var _barricades_before: int = 0
var _failures: int = 0


func _process(_delta: float) -> bool:
	_stage_frames += 1
	match _stage:
		Stage.SETUP:
			if _stage_frames < 3:
				return false
			_setup()
			_go(Stage.GATHER)
		Stage.GATHER:
			_run_gather()
		Stage.BUILD:
			_run_build()
		Stage.KILL_PLAYER:
			_run_kill_player()
		Stage.KILL_TURRET:
			_run_kill_turret()
		Stage.DONE:
			print("[TEST] total failures = %d" % _failures)
			quit(1 if _failures > 0 else 0)
			return true
	return false


func _go(next: int) -> void:
	print("[DBG] stage %d -> %d, build_zone valid=%s queued=%s" % [_stage, next,
		is_instance_valid(_build_zone),
		is_instance_valid(_build_zone) and _build_zone.is_queued_for_deletion()])
	_stage = next
	_stage_frames = 0


func _check(title: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failures += 1
	print("[%s] %s %s" % ["PASS" if ok else "FAIL", title, detail])


func _setup() -> void:
	_gm = root.get_node_or_null("GameManager")
	_check("GameManager autoload found", _gm != null)
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	_player = _main.get_node_or_null("Player") as Node2D
	_resource_node = _main.get_node_or_null("WoodNode1") as Node2D
	_build_zone = _main.get_node_or_null("BuildBarricade") as Area2D

	# MainMenuUI ставит дерево на паузу до нажатия «ИГРАТЬ». Нажимаем его так же, как игрок.
	var menu: Node = _find_main_menu(_main)
	_check("MainMenuUI found", menu != null)
	if menu != null:
		menu.call("_on_play_pressed")
	_check("tree unpaused after play", not root.get_tree().paused)
	_check("Player found", _player != null)
	_check("WoodNode1 in group wood_node", _resource_node != null and _resource_node.is_in_group("wood_node"))
	_check("BuildBarricade found", _build_zone != null)


# --- 1. Gather -------------------------------------------------------------

func _run_gather() -> void:
	if _player == null or _resource_node == null:
		_check("gather", false, "nodes missing")
		_go(Stage.DONE)
		return
	if _stage_frames == 1:
		_player.global_position = _resource_node.global_position + Vector2(8.0, 0.0)
	var carried: int = _player.get("backpack").size()
	if carried > 0:
		_check("player gathers resource", true, "backpack = %d" % carried)
		_go(Stage.BUILD)
	elif _stage_frames > STAGE_TIMEOUT_FRAMES:
		_check("player gathers resource", false, "backpack empty after timeout")
		_go(Stage.BUILD)


# --- 2. Build via BuildZone ------------------------------------------------

func _run_build() -> void:
	if _stage_frames == 1:
		if not is_instance_valid(_build_zone) or _gm == null:
			_check("build via BuildZone", false, "nodes missing")
			_go(Stage.KILL_PLAYER)
			return
		_gm.reset_resources()
		_gm.add_resource("wood", 100)
		_barricades_before = _count_barricades()
		_player.global_position = _build_zone.global_position
	# Одноразовая зона удаляется после постройки, поэтому опираемся на число барикад.
	var built: int = _count_barricades() - _barricades_before
	if built > 0:
		_check("build via BuildZone", true, "barricade spawned, wood left = %d" % _gm.wood)
		_go(Stage.KILL_PLAYER)
	elif _stage_frames > STAGE_TIMEOUT_FRAMES:
		_check("build via BuildZone", false, "barricade not spawned, wood = %d" % _gm.wood)
		_go(Stage.KILL_PLAYER)


## Количество узлов с заданным скриптом (по имени файла) в Main, включая вложенные.
func _count_nodes_with_script(file_name: String) -> int:
	return _count_in(_main, file_name)


func _count_in(node: Node, file_name: String) -> int:
	var count: int = 0
	for child: Node in node.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with(file_name):
			count += 1
		count += _count_in(child, file_name)
	return count


## Считает барикады в Main по скрипту Barricade.gd (scene_file_path у инстансов может быть пуст).
func _count_barricades() -> int:
	var count: int = 0
	for child: Node in _main.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("Barricade.gd"):
			count += 1
	return count


# --- 3. Player auto-fire kills zombie --------------------------------------

func _run_kill_player() -> void:
	if _stage_frames % 120 == 0:
		print("[DBG] kill_player f=%d zombie valid=%s hp=%s pos=%s player=%s bullets=%d" % [
			_stage_frames, is_instance_valid(_zombie),
			_zombie.get_hp() if is_instance_valid(_zombie) else -1,
			_zombie.global_position if is_instance_valid(_zombie) else Vector2.ZERO,
			_player.global_position, _count_nodes_with_script("Bullet.gd")])
	if _stage_frames == 1:
		_player.global_position = Vector2(-300.0, 200.0)
		_zombie = _spawn_zombie(Vector2(-300.0, 50.0))
		_check("zombie in group enemies", _zombie.is_in_group("enemies"))
	if _zombie_is_gone():
		_check("player kills zombie", true)
		_go(Stage.KILL_TURRET)
	elif _stage_frames > STAGE_TIMEOUT_FRAMES:
		var zombie_valid: bool = is_instance_valid(_zombie)
		print("[DBG] kill_player: zombie valid=%s dead=%s" % [zombie_valid,
			zombie_valid and _zombie.is_dead()])
		print("[DBG] kill_player: player=%s bullets=%d enemies=%d" % [_player.global_position,
			_count_nodes_with_script("Bullet.gd"), get_nodes_in_group("enemies").size()])
		_check("player kills zombie", false, "zombie valid=%s" % zombie_valid)
		_go(Stage.KILL_TURRET)


# --- 4. Turret kills zombie ------------------------------------------------

func _run_kill_turret() -> void:
	if _stage_frames == 1:
		# Игрок далеко, чтобы убила именно турель.
		_player.global_position = Vector2(-600.0, -600.0)
		var turret: Node2D = (load(TURRET_SCENE_PATH) as PackedScene).instantiate() as Node2D
		_main.add_child(turret)
		turret.global_position = Vector2(300.0, -100.0)
		_zombie = _spawn_zombie(Vector2(300.0, -250.0))
	if _zombie_is_gone():
		_check("turret kills zombie", true)
		_go(Stage.DONE)
	elif _stage_frames > STAGE_TIMEOUT_FRAMES:
		_check("turret kills zombie", false, "zombie hp = %d" % _zombie.get_hp())
		_go(Stage.DONE)


# --- Helpers ----------------------------------------------------------------

## Ищет узел MainMenuUI среди потомков Main (по имени скрипта, без типизации).
func _find_main_menu(node: Node) -> Node:
	for child: Node in node.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("MainMenuUI.gd"):
			return child
		var found: Node = _find_main_menu(child)
		if found != null:
			return found
	return null


func _spawn_zombie(pos: Vector2) -> Node2D:
	var zombie: Node2D = (load(ZOMBIE_SCENE_PATH) as PackedScene).instantiate() as Node2D
	_main.add_child(zombie)
	zombie.global_position = pos
	return zombie


func _zombie_is_gone() -> bool:
	if not is_instance_valid(_zombie):
		return true
	return _zombie.is_dead()
