extends Node
## SaveGame autoload: the one place that writes and loads the save (PRD save-game, ADR
## single-slot-json-save-in-user-written-on-every-autosave-moment). Thin: the file is [SaveFile], the state is
## [GameStateCodec], the live scene's contribution comes from [SaveScenes]; this node decides when to save.
##
## Autosave moments call [method save_now] (the scene that is live must be registered in [SaveScenes], otherwise
## nothing is written); progress inside a long moment (a cafe session) calls [method save_soon]. The save is read
## once at launch (behind the boot notice) into GameState; the main menu's Continue then only routes to the saved
## scene. Disabled in headless runs, with the user argument `--no-save`, and in runs of the editor build (F6, `$GODOT
## --path .`, screenshots) unless `--save` is given, so tests, sims and dev runs never touch the player's file.

## A save is being written; the corner indicator listens. [param show_icon] false for the silent saves.
signal saving_started(reason: StringName, show_icon: bool, ok: bool)

## Silent saves of the same kind are written at most once per this many seconds ([method save_soon]).
const SOON_INTERVAL_SEC := 3.0
## Focus-out saves are throttled to one per this many seconds.
const FOCUS_THROTTLE_SEC := 2.0

## False in headless runs, with `--no-save` and in editor-build runs without `--save`: nothing is read or written.
var enabled: bool = true
## A save was discarded at launch (older version, corrupt, or a missing resource); the main menu says so once.
var discard_notice: bool = false

var _has_save: bool = false
## The scene dictionary of the save on disk: `{"id": String, "data": Dictionary}`.
var _saved_scene: Dictionary = {}
var _last_frame: int = -1
var _last_digest: int = 0
var _last_focus_ms: int = -100000
var _soon_timer: Timer
var _soon_reason: StringName = &"progress"
var _js_hidden_cb: JavaScriptObject
var _js_pagehide_cb: JavaScriptObject


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: PackedStringArray = OS.get_cmdline_user_args()
	# A run from the editor build (F6, `$GODOT --path .`, screenshots) would overwrite the real save with a fresh
	# game: it saves only with the opt-in `--save`.
	var dev_run: bool = OS.has_feature("editor") and not args.has("--save")
	enabled = DisplayServer.get_name() != "headless" and not args.has("--no-save") and not dev_run
	_soon_timer = Timer.new()
	_soon_timer.one_shot = true
	_soon_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_soon_timer.timeout.connect(func() -> void: save_now(_soon_reason, false))
	add_child(_soon_timer)
	if not enabled:
		return
	load_at_boot()
	if OS.has_feature("web"):
		_hook_web_visibility()


## Whether a usable save is on disk (the main menu shows Continue).
func has_save_file() -> bool:
	return enabled and _has_save


## True once after a save was discarded at launch; reading it clears it.
func consume_discard_notice() -> bool:
	var notice: bool = discard_notice
	discard_notice = false
	return notice


## True once after a saved expedition could not be restored at launch; reading it clears it.
## Reads the save into GameState. A missing file is silent; any other problem discards the save and raises the
## discard notice. GameState is untouched when anything is wrong.
func load_at_boot() -> void:
	_has_save = false
	_saved_scene = {}
	var result: Dictionary = SaveFile.read()
	var status: int = result["status"]
	if status == SaveFile.Status.MISSING:
		return
	var reason: String = ""
	if status == SaveFile.Status.VERSION_MISMATCH:
		reason = "save version differs"
	elif status != SaveFile.Status.OK:
		reason = "save file is corrupt"
	else:
		var game: Dictionary = result["game"]
		reason = _apply(game)
	if not reason.is_empty():
		push_warning("SaveGame: discarding the save (%s)" % reason)
		SaveFile.delete()
		discard_notice = true
		EventBus.save_deleted.emit()


## Writes the save now. Returns false (silently) when saving is off or no scene that can be saved is live. [param
## show_icon] false hides the corner cauldron (tab-hidden, main-menu and progress saves).
func save_now(reason: StringName, show_icon: bool = true) -> bool:
	if not enabled:
		return false
	var scene: Dictionary = SaveScenes.snapshot()
	if scene.is_empty():
		return false
	return _write(reason, scene, show_icon)


## Writes the current GameState with the bakery as the scene to continue in, whatever is live (the debug menu's fresh
## and end games: the debug menu and the game menu overlay are not registered scenes).
func replace_with_current(reason: StringName) -> bool:
	if not enabled:
		return false
	return _write(reason, {"id": "bakery", "data": {}}, true)


## A silent save soon: at most one write per [constant SOON_INTERVAL_SEC], and the last request is always written
## (progress inside a cafe session survives a closed tab).
func save_soon(reason: StringName = &"progress") -> void:
	if not enabled:
		return
	_soon_reason = reason
	if _soon_timer.time_left > 0.0:
		return
	_soon_timer.start(SOON_INTERVAL_SEC)


## Routes to the saved scene (the game state is already loaded). Returns false when there is no save.
func continue_game() -> bool:
	if not has_save_file() or _saved_scene.is_empty():
		return false
	StoryDirector.clear_run_records()
	SceneRouter.goto(StringName(_saved_scene["id"]), {SaveScenes.KEY_RESUME: _saved_scene["data"]})
	return true


func delete_save() -> void:
	SaveFile.delete()
	_has_save = false
	_saved_scene = {}
	EventBus.save_deleted.emit()


func _exit_tree() -> void:
	# Quitting: no scene is live any more. A Callable left in the static registry would outlive the engine's teardown
	# and crash it (recursive_mutex lock failed on exit).
	SaveScenes.clear()


func _notification(what: int) -> void:
	if not enabled:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_on_hide()


func _save_on_hide() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_focus_ms < int(FOCUS_THROTTLE_SEC * 1000.0):
		return
	_last_focus_ms = now
	save_now(&"focus_out", false)


## Decodes the saved game into GameState. Returns "" or the reason it was refused.
func _apply(game: Dictionary) -> String:
	var scene: Variant = game.get("scene")
	var state: Variant = game.get("state")
	if typeof(scene) != TYPE_DICTIONARY or typeof(state) != TYPE_DICTIONARY:
		return "scene or state is missing"
	var scene_id: Variant = scene.get("id")
	if typeof(scene_id) != TYPE_STRING or not SceneRouter.has_scene(StringName(scene_id)):
		return "unknown scene %s" % scene_id
	if typeof(scene.get("data")) != TYPE_DICTIONARY:
		return "scene data is missing"
	var reason: String = GameState.from_dict(state)
	if not reason.is_empty():
		return reason
	# The scene's own data (a dungeon run) is checked now, once the game state it depends on is loaded. Strict (ADR
	# strict-save-format-versioning...): a run that cannot be restored discards the whole save, and GameState goes back
	# to a fresh game.
	var resume_problem: String = SaveScenes.validate_resume(StringName(scene_id), scene["data"])
	if not resume_problem.is_empty():
		GameState.start_new_game()
		return "the saved %s cannot be resumed (%s)" % [scene_id, resume_problem]
	_saved_scene = {"id": scene_id, "data": scene["data"]}
	_has_save = true
	return ""


func _write(reason: StringName, scene: Dictionary, show_icon: bool) -> bool:
	var payload: Dictionary = {"state": GameState.to_dict(), "scene": scene}
	var digest: int = hash(JSON.stringify(payload))
	var frame: int = Engine.get_process_frames()
	if frame == _last_frame and digest == _last_digest:
		return true
	_last_frame = frame
	_last_digest = digest
	var ok: bool = SaveFile.write(payload)
	if ok:
		_has_save = true
		_saved_scene = scene
		EventBus.game_saved.emit(reason)
	else:
		EventBus.save_failed.emit(reason)
	if show_icon:
		saving_started.emit(reason, true, ok)
	return ok


## The web build: window blur does not fire on every way a page goes to the background, so also listen to the page
## visibility and pagehide. The callback must live in a member or it is garbage collected.
func _hook_web_visibility() -> void:
	var document: JavaScriptObject = JavaScriptBridge.get_interface("document")
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if document == null or window == null:
		return
	_js_hidden_cb = JavaScriptBridge.create_callback(_on_js_visibility)
	_js_pagehide_cb = JavaScriptBridge.create_callback(_on_js_pagehide)
	document.addEventListener("visibilitychange", _js_hidden_cb)
	window.addEventListener("pagehide", _js_pagehide_cb)


func _on_js_visibility(_args: Array) -> void:
	if str(JavaScriptBridge.eval("document.visibilityState")) == "hidden":
		_save_on_hide()


func _on_js_pagehide(_args: Array) -> void:
	_save_on_hide()
