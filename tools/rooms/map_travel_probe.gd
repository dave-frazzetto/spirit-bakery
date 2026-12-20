extends Node
## Screenshot probe for the map travel (tools/web_shots, runs invisibly in a web build): starts a dungeon run in the
## first stitched room, beats every enemy without a fight, walks through door 0 and takes shots through the trip:
## the map covering the room, the token on its way, arrived, the new room fading in.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/map_travel_probe.gd <png prefix> 1920x1080

## Seconds after the door of each shot, and its name.
const SHOTS: Array = [[0.2, "a_cover"], [0.6, "b_depart"], [1.1, "c_walk"], [1.9, "d_arrived"], [2.3, "e_uncover"], [3.2, "f_room"]]

var host: Node


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var run_node: DungeonRun = null
	for i: int in 400:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	world.enemies_move = false
	for enemy: WorldEnemy in world.get_enemies():
		world.finish_fight(enemy, true)
	await get_tree().create_timer(0.6).timeout
	print("map travel probe: door 0 opens: ", world.enter_door(0))
	var elapsed: float = 0.0
	for shot: Array in SHOTS:
		await get_tree().create_timer(shot[0] - elapsed).timeout
		elapsed = shot[0]
		await host.shot(shot[1])
	print("map travel probe: state ", run_node.get_state(), " node ", run_node.get_run().current_node_id)
