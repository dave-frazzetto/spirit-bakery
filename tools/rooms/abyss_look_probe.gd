extends Node
## Screenshot probe for the abyss's look (tools/web_shots, runs invisibly in a web build): the abyss edge room at its
## spawn, then a stitched room at its spawn and at a few points across it.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/abyss_look_probe.gd <png prefix> 1920x1080

var host: Node


func _wait_exploring() -> DungeonRun:
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	return run_node


func _prepare() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func run() -> void:
	_prepare()
	SceneRouter.goto(&"dungeon")
	var edge: DungeonRun = await _wait_exploring()
	edge.get_world().enemies_move = false
	await _seconds(1.0)
	await host.shot("a_edge_spawn")
	var witch_start: Vector3 = edge.get_world().get_witch().global_position
	edge.get_world().teleport_witch(witch_start + Vector3(0, 0, -9))
	await _seconds(1.2)
	await host.shot("b_edge_deeper")
	_prepare()
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	await _seconds(0.3)
	var room: DungeonRun = await _wait_exploring()
	var world: RoomWorld = room.get_world()
	world.enemies_move = false
	await _seconds(1.0)
	await host.shot("c_room_spawn")
	var spots: Array[GatheringSpot] = world.get_gathering_spots()
	var enemies: Array[WorldEnemy] = world.get_enemies()
	var targets: Array[Vector3] = []
	if not enemies.is_empty():
		targets.append(enemies[enemies.size() - 1].global_position + Vector3(2.5, 0, 2.5))
	if not spots.is_empty():
		targets.append(spots[spots.size() - 1].global_position + Vector3(1.5, 0, 1.5))
	if world.get_door(0) != null:
		targets.append(world.get_door(0).global_position + world.get_door(0).global_basis.z * 4.0)
	var i: int = 0
	for at: Vector3 in targets:
		world.teleport_witch(at)
		await _seconds(1.2)
		await host.shot("d_room_%d" % i)
		i += 1
	if not enemies.is_empty():
		world.teleport_witch(room.get_world().get_witch().global_position)
		await _seconds(0.5)
		world.trigger_encounter(enemies[enemies.size() - 1])
		await _seconds(3.5)
		await host.shot("e_fight")
