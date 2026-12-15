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

static var _active: Dictionary = {}


## Registers the live scene. [param provider] returns the state the scene contributes (empty when none).
## [param continue_as] is the scene id Continue opens instead of this one (empty: this scene). [param manual_save]
## false hides the game menu's Save game button (the scene cannot be resumed faithfully yet).
static func register(scene_id: StringName, provider: Callable, continue_as: StringName = &"",
		manual_save: bool = true) -> void:
	_active = {
		"id": scene_id, "provider": provider, "continue_as": continue_as,
		"manual_save": manual_save, "owner": provider.get_object(),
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
	var continue_as: StringName = _active["continue_as"]
	return {"id": String(continue_as if continue_as != &"" else _active["id"]), "data": data}


static func clear() -> void:
	_active = {}
