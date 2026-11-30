class_name PerkScene
extends Control
## Shared entry / exit routing of the three perk scenes (SDD 8.4). A perk scene
## receives the [RunState] in its payload under [constant SceneRouter.KEY_RUN],
## may be used once per visit, and returns to the map with the same run.
##
## Subclasses override [method _setup] (called from _ready, after the run exists)
## and [method _prepare_standalone_run].

var run: RunState
## True while something (dialogue, animation) must finish before the scene may be left.
var _busy: bool = false


func receive_payload(payload: Dictionary) -> void:
	run = payload.get(SceneRouter.KEY_RUN) as RunState


func _ready() -> void:
	if run == null:
		# Started on its own (F6): make a throwaway run from the persistent state.
		run = RunState.start(null, GameState.deck, GameState.max_health)
		_prepare_standalone_run()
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


## Leaves through the router, handing the run back to the map.
func leave() -> void:
	if _busy:
		return
	SceneRouter.return_to_caller({SceneRouter.KEY_RUN: run}, &"dungeon_map")
