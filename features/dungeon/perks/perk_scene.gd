class_name PerkScene
extends Control
## Shared base of the three perk overlays (SDD 8.4). The host instances the scene
## over the 3D room and gives it the [RunState] with [method setup_run] (before
## add_child) or a payload under [constant SceneRouter.KEY_RUN]. A perk may be
## used once per visit; [method leave] emits [signal finished] and the host frees it.
##
## Subclasses override [method _setup] (called from _ready, after the run exists)
## and [method _prepare_standalone_run].

## Emitted when the player leaves; the run was changed in place.
signal finished

var run: RunState
## The host's story context ([StoryTriggers] keys) for the perk's story triggers. Set by the host before
## add_child; when empty (F6) the perk builds a run-mode one for the current node.
var story_context: Dictionary = {}
## True while something (dialogue, animation) must finish before the scene may be left.
var _busy: bool = false


## Gives the overlay the run to act on. Call before add_child.
func setup_run(new_run: RunState) -> void:
	run = new_run


func receive_payload(payload: Dictionary) -> void:
	run = payload.get(SceneRouter.KEY_RUN) as RunState


func _ready() -> void:
	if run == null:
		# Started on its own (F6): make a throwaway run from the persistent state.
		run = RunState.start(null, GameState.deck, GameState.max_health)
		_prepare_standalone_run()
	if story_context.is_empty():
		story_context = {
			StoryTriggers.RUN_MODE: StoryTriggers.MODE_RUN,
			StoryTriggers.NODE_ID: run.current_node_id,
			StoryTriggers.TOUCH: InputMode.is_touch(),
		}
	_setup()


## Override: wire the scene's nodes.
func _setup() -> void:
	pass


## Override: tweak the throwaway run when the scene is launched alone.
func _prepare_standalone_run() -> void:
	pass


## True once this visit's single use has been spent.
func is_used() -> bool:
	return run.is_perk_used(run.current_node_id)


func mark_used() -> void:
	run.mark_perk_used(run.current_node_id)


## True while the scene cannot be left yet (a line or animation is playing).
func is_busy() -> bool:
	return _busy


## Ends the visit: the host listens to [signal finished] and frees the overlay.
func leave() -> void:
	if _busy:
		return
	finished.emit()
