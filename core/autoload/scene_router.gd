extends Node
## SceneRouter autoload: every scene transition goes through here (SDD 5.2).
##
## Usage: [code]SceneRouter.goto(&"combat", {SceneRouter.KEY_COMBAT_REQUEST: req})[/code].
## The router instantiates the target scene and, if its root script defines
## [code]func receive_payload(payload: Dictionary) -> void[/code], calls it BEFORE
## the scene enters the tree, so [code]_ready()[/code] can already use the payload.
## Scenes must not load each other's .tscn files: they refer to scenes by id.
##
## Return convention: a scene that is "called" (combat started on its own) receives
## [constant KEY_RETURN_SCENE] and [constant KEY_RETURN_PAYLOAD]; when it finishes
## it calls [method return_to_caller] with its result keys merged in.

signal scene_changed(scene_id: StringName)

const KEY_RETURN_SCENE := &"return_scene"
const KEY_RETURN_PAYLOAD := &"return_payload"
const KEY_COMBAT_REQUEST := &"combat_request"
const KEY_COMBAT_RESULT := &"combat_result"
const KEY_RUN := &"run"
## Debug (dungeon payload): start the run past the edge of the abyss, in the first stitched room.
const KEY_SKIP_TO_GENERATED := &"skip_to_generated"
## Debug (dungeon payload, int): start the run in a stitched room of this map level or deeper (the last level: the
## boss's room).
const KEY_SKIP_TO_LEVEL := &"skip_to_level"

## Scene id -> scene path. The one place that knows where feature scenes live.
const SCENES: Dictionary[StringName, String] = {
	&"studio_logo": "res://core/ui/studio_logo/studio_logo.tscn",
	&"boot_notice": "res://core/ui/boot_notice/boot_notice.tscn",
	&"main_menu": "res://features/main_menu/main_menu.tscn",
	&"intro": "res://features/intro/intro.tscn",
	&"first_pastry_story": "res://features/first_pastry_story/first_pastry_story.tscn",
	&"grimoire": "res://features/grimoire/grimoire.tscn",
	&"bakery": "res://features/bakery/bakery.tscn",
	&"dungeon": "res://features/dungeon/run/dungeon_run.tscn",
	&"prologue": "res://features/dungeon/run/prologue_run.tscn",
	&"bring_home": "res://features/dungeon/bring_home/bring_home_screen.tscn",
	&"combat": "res://features/combat/scenes/combat_scene.tscn",
	&"combat_test": "res://features/combat/debug/combat_test.tscn",
	&"pastry_time": "res://features/pastry_time/pastry_time.tscn",
	&"shift_results": "res://features/pastry_time/shift_results.tscn",
	&"shop_front": "res://features/shop_front/shop_front.tscn",
	&"debug_menu": "res://features/debug_menu/debug_menu.tscn",
}

var current_scene_id: StringName = &""
## The scene the player came from, known from the new scene's own _ready on (&"" for the first scene; the same scene
## again after a reload). A room uses it to decide where she appears (the bakery: at the door she came through).
var previous_scene_id: StringName = &""
## The payload the current scene was started with.
var current_payload: Dictionary = {}
## The scene node the router instantiated last (null before the first goto).
var current_scene_node: Node = null
var _changing: bool = false
## Scenes kept in memory by [method preload_scene].
var _kept: Dictionary[StringName, PackedScene] = {}
## Optional parent for routed scenes (automated tests). When null, routed scenes
## replace [member SceneTree.current_scene] under the tree root.
var _host: Node = null


func _ready() -> void:
	# The main scene is not current yet while autoloads are readied.
	_detect_initial_scene.call_deferred()


func _detect_initial_scene() -> void:
	var root_scene: Node = get_tree().current_scene
	if root_scene != null and current_scene_id == &"":
		current_scene_id = _id_for_path(root_scene.scene_file_path)


func has_scene(scene_id: StringName) -> bool:
	return SCENES.has(scene_id)


## Switches to [param scene_id], passing [param payload]. Deferred, so it is
## safe to call from signal handlers and input callbacks. While a switch is
## pending further calls are ignored (double clicks cannot route twice).
func goto(scene_id: StringName, payload: Dictionary = {}) -> void:
	if not SCENES.has(scene_id):
		push_error("SceneRouter: unknown scene id '%s'" % scene_id)
		return
	if _changing:
		return
	_changing = true
	_switch.call_deferred(scene_id, payload)


## Goes back to the scene stored in [constant KEY_RETURN_SCENE] of the current
## payload, with the stored return payload merged with [param result].
## Falls back to [param fallback_scene] if the current scene was not "called".
func return_to_caller(result: Dictionary = {}, fallback_scene: StringName = &"main_menu") -> void:
	var target: StringName = current_payload.get(KEY_RETURN_SCENE, fallback_scene)
	var payload: Dictionary = (current_payload.get(KEY_RETURN_PAYLOAD, {}) as Dictionary).duplicate()
	payload.merge(result, true)
	goto(target, payload)


## Builds the scene registered as [param scene_id] WITHOUT switching to it: the
## caller adds the returned node where it wants (for example the combat scene as
## an overlay inside a dungeon room). [code]receive_payload[/code] is called
## before it is returned, as for [method goto]. Returns null for unknown ids.
## This keeps "never load another feature's .tscn": callers still refer by id.
func instantiate(scene_id: StringName, payload: Dictionary = {}) -> Node:
	if not SCENES.has(scene_id):
		push_error("SceneRouter: unknown scene id '%s'" % scene_id)
		return null
	var packed: PackedScene = load(SCENES[scene_id]) as PackedScene
	if packed == null:
		push_error("SceneRouter: could not load '%s'" % SCENES[scene_id])
		return null
	var scene: Node = packed.instantiate()
	if scene.has_method(&"receive_payload"):
		scene.call(&"receive_payload", payload)
	return scene


## Loads the scene registered as [param scene_id] now and keeps it for the rest of the launch, so a later
## [method instantiate] or [method goto] does not stop the game to read it. False for unknown ids.
func preload_scene(scene_id: StringName) -> bool:
	if not SCENES.has(scene_id):
		push_error("SceneRouter: unknown scene id '%s'" % scene_id)
		return false
	if not _kept.has(scene_id):
		var packed: PackedScene = load(SCENES[scene_id]) as PackedScene
		if packed == null:
			push_error("SceneRouter: could not load '%s'" % SCENES[scene_id])
			return false
		_kept[scene_id] = packed
	return true


## The scene without its root script, for drawing it once ahead of time ([BootWarmUp]): its nodes show, but the root, which
## is what saves, registers and starts stories, does nothing. Its sounds do not start either. Null for unknown ids.
func instantiate_bare(scene_id: StringName) -> Node:
	if not preload_scene(scene_id):
		return null
	var scene: Node = _kept[scene_id].instantiate()
	scene.set_script(null)
	for player: Node in scene.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).autoplay = false
	return scene


func is_changing() -> bool:
	return _changing


## Automated tests: route scenes under [param host] instead of replacing the
## tree's current scene (so the test runner is never freed). Pass null to reset.
func set_host(host: Node) -> void:
	_host = host
	current_scene_node = null


func _switch(scene_id: StringName, payload: Dictionary) -> void:
	var packed: PackedScene = load(SCENES[scene_id]) as PackedScene
	if packed == null:
		push_error("SceneRouter: could not load '%s'" % SCENES[scene_id])
		_changing = false
		return
	var scene: Node = packed.instantiate()
	if scene.has_method(&"receive_payload"):
		scene.call(&"receive_payload", payload)
	var tree: SceneTree = get_tree()
	var old: Node = current_scene_node if is_instance_valid(current_scene_node) else null
	if old == null and _host == null:
		old = tree.current_scene
	if is_instance_valid(old):
		old.get_parent().remove_child(old)
		old.queue_free()
	# Clear before add_child so a scene may route again from its own _ready. The scene it leaves is known by then.
	previous_scene_id = current_scene_id
	_changing = false
	if _host != null and is_instance_valid(_host):
		_host.add_child(scene)
	else:
		tree.root.add_child(scene)
		tree.current_scene = scene
	current_scene_node = scene
	current_scene_id = scene_id
	current_payload = payload
	_changing = false
	scene_changed.emit(scene_id)
	EventBus.scene_changed.emit(scene_id)


func _id_for_path(path: String) -> StringName:
	for id: StringName in SCENES:
		if SCENES[id] == path:
			return id
	return &""
