class_name SaveScenes
extends RefCounted
## Which scene is live and what it contributes to the save (ADR scenes-contribute-save-state-through-a-core-scene-registry,
## same pattern as [LiveSession]): a scene registers itself in _ready and unregisters in _exit_tree; [SaveGame] asks
## the registry what to write. One active entry only, so the registry never reads SceneRouter (its current_scene_id
## is stale while a scene's _ready runs). A scene that never registers (prologue, intro, main menu, grimoire, Combat
## Test, debug menu) is never saved.
##
## Static state, no node.

## Payload key a resumed scene reads in receive_payload: the dictionary its provider returned when saved.
const KEY_RESUME := &"save_resume"

## Key a provider may put in its dictionary to send Continue to another scene instead (its state is then not saved):
## `{KEY_CONTINUE_AS: &"bakery"}`. A scene that cannot describe itself right now (a dungeon run that just ended) uses it.
const KEY_CONTINUE_AS := &"continue_as"
## Beside [constant KEY_CONTINUE_AS]: the dictionary that other scene resumes from (none: it starts as on a normal visit).
const KEY_CONTINUE_DATA := &"continue_data"

## Scenes whose saved data is checked at launch, before Continue is offered: scene id -> script with a
## `static func validate_resume(data: Dictionary) -> String` ("" = usable, else why not). Paths by string so core never
## imports a feature (same pattern as [member SceneRouter.SCENES]). A scene absent here has nothing to check.
const RESUME_VALIDATORS: Dictionary[StringName, String] = {
	&"dungeon": "res://features/dungeon/logic/run_save.gd",
	&"bring_home": "res://features/dungeon/logic/bring_home.gd",
}

static var _active: Dictionary = {}


## Registers the live scene. [param owner] is the scene registering (the one [method unregister] must name: a
## lambda's [method Callable.get_object] is its script, not the scene, so the owner is never read from the provider).
## [param provider] returns the state the scene contributes (empty when none).
## [param continue_as] is the scene id Continue opens instead of this one (empty: this scene). [param manual_save]
## false hides the game menu's Save game button (the scene cannot be resumed faithfully yet).
static func register(owner: Object, scene_id: StringName, provider: Callable, continue_as: StringName = &"",
		manual_save: bool = true) -> void:
	_active = {
		"id": scene_id, "provider": provider, "continue_as": continue_as,
		"manual_save": manual_save, "owner": owner,
	}


## Removes the entry of [param scene_id] only when [param owner] is the object that registered it (a newer scene may
## already have replaced it).
static func unregister(scene_id: StringName, owner: Object) -> void:
	if _active.is_empty() or _active["id"] != scene_id or _active["owner"] != owner:
		return
	_active = {}


static func has_active() -> bool:
	return not _active.is_empty()


## True when the game menu may offer Save game here.
static func can_manual_save() -> bool:
	return not _active.is_empty() and _active["manual_save"]


## `{"id": <scene Continue opens>, "data": <provider result>}`, or {} when no scene is registered.
static func snapshot() -> Dictionary:
	if _active.is_empty():
		return {}
	var provider: Callable = _active["provider"]
	var data: Dictionary = provider.call() if provider.is_valid() else {}
	if data.has(KEY_CONTINUE_AS):
		return {"id": String(data[KEY_CONTINUE_AS]), "data": data.get(KEY_CONTINUE_DATA, {})}
	var continue_as: StringName = _active["continue_as"]
	return {"id": String(continue_as if continue_as != &"" else _active["id"]), "data": data}


## Why the saved [param data] of [param scene_id] cannot be resumed, or "" when it can (or the scene has no validator).
static func validate_resume(scene_id: StringName, data: Dictionary) -> String:
	if not RESUME_VALIDATORS.has(scene_id):
		return ""
	var script: GDScript = load(RESUME_VALIDATORS[scene_id]) as GDScript
	if script == null:
		return "no validator for %s" % scene_id
	return String(script.call("validate_resume", data))


static func clear() -> void:
	_active = {}
