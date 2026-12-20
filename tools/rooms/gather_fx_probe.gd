extends Node
## Screenshot probe for the gathering reactions (tools/web_shots, runs invisibly in a web build): starts a dungeon run in
## its first stitched room (rebuilt from other seeds until it has a bush, a tree and a barrel), clears the enemies away,
## and presses one spot of each kind with the animations on, taking shots through the reaction: Obi's move and the
## shake, the poof, the icons flying to the bag, the spot gone.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/gather_fx_probe.gd <png prefix> 1920x1080

## Seconds after the press of each shot, and its name.
const SHOTS: Array = [[0.12, "a_obi"], [0.35, "b_shake"], [0.62, "c_poof"], [0.9, "d_flight"], [1.6, "e_gone"]]

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _kinds(world: RoomWorld) -> Dictionary:
	var found: Dictionary = {}
	for spot: GatheringSpot in world.get_gathering_spots():
		if not found.has(spot.get_kind()) and not spot.is_depleted():
			found[spot.get_kind()] = spot
	return found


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
	var spots: Dictionary = _kinds(world)
	var seed_value: int = 1
	while spots.size() < 3 and seed_value < 200:
		if run_node.rebuild_room(seed_value):
			await get_tree().process_frame
			spots = _kinds(world)
		seed_value += 1
	print("gather probe: kinds found ", spots.keys(), " after seed ", seed_value)
	world.enemies_move = false
	for enemy: WorldEnemy in world.get_enemies():
		enemy.vanish()
	await _seconds(0.5)
	for kind: int in [GatherFxSettings.Kind.BUSH, GatherFxSettings.Kind.TREE, GatherFxSettings.Kind.BARREL]:
		if not spots.has(kind):
			continue
		var spot: GatheringSpot = spots[kind]
		world.teleport_witch(spot.global_position + Vector3(1.4, 0, 0.5))
		await _seconds(0.9)
		world.harvest(spot)
		var elapsed: float = 0.0
		for shot: Array in SHOTS:
			await _seconds(float(shot[0]) - elapsed)
			elapsed = float(shot[0])
			await host.shot("%d_%s" % [kind, shot[1]])
		print("gather probe: kind ", kind, " gone=", not spot.visible, " bag=", run_node.get_hud().get_ingredients_text())
