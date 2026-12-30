extends Node
## Sweep probe (docs/balance/sweep.md): the first stitched room, then a newly discovered ingredient's reveal (black
## silhouette, then lit with its name).
##   node tools/web_shots/run.mjs <out> tools/web_shots/sweep/reveal_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	for i: int in 900:
		await get_tree().process_frame
		var run_node := SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	await _wait(1.5)
	await host.shot("reveal_0_room")
	GameState.add_ingredient(&"deep_cave_bat_wings", 3)
	await _wait(0.9)
	await host.shot("reveal_1_silhouette")
	await _wait(1.2)
	await host.shot("reveal_2_lit")
