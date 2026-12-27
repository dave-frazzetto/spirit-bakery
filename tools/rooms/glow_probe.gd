extends Node
## Screenshot probe for the dungeon's glows (tools/web_shots, runs invisibly in a web build). One part per run (run.mjs
## stops after 100 s), named in the query; add `&touch=1` for touch mode (no bloom):
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/glow_probe.gd <png prefix> 1920x1080 "?part=edge"
## Parts: edge (the lamps of the abyss edge room, the witch behind and beside one, the gates open, a fight), rooms (the
## campfire, the cauldron, a paper lantern), final (the pentagram, guarded and open), prologue, home (bakery, shop front).

const RUN_SEED := 7

var host: Node


func run() -> void:
	var query: String = str(JavaScriptBridge.eval("location.search", true))
	for part: String in ["edge", "rooms", "final", "prologue", "home"]:
		if (query + "&").contains("part=%s&" % part):
			await call("_part_" + part)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _open(payload: Dictionary) -> RoomWorld:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", payload)
	await _seconds(0.3)
	var run_node: DungeonRun = null
	for i: int in 900:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	world.enemies_move = false
	await _seconds(0.8)
	return world


func _view(world: RoomWorld, at: Vector3, shot_name: String) -> void:
	world.set_exploring(false)
	world.teleport_witch(at * Vector3(1, 0, 1))
	world.get_camera().snap()
	await _seconds(0.5)
	await host.shot(shot_name)


func _part_edge() -> void:
	var world: RoomWorld = await _open({})
	var entry: Node = world.get_layout().get_node("EntryRoom")
	for lamp: String in ["PropLanternStart", "PropMushroomsCor", "PropCandlesCor", "PropFlamesMouth"]:
		var at: Vector3 = (entry.get_node(lamp) as Node3D).global_position
		await _view(world, at + Vector3(-1.2 * signf(at.x), 0, 0.8), "edge_%s" % lamp)
	var lantern: Vector3 = (entry.get_node("PropLanternStart") as Node3D).global_position
	await _view(world, lantern + Vector3(-0.45, 0, -0.5), "edge_witch_behind")
	await _view(world, lantern + Vector3(-0.35, 0, 0.45), "edge_witch_before")
	for enemy: WorldEnemy in world.get_enemies():
		world.finish_fight(enemy, true)
	await _view(world, Vector3(0, 0, -37.0), "edge_gates_open")
	world = await _open({})
	world.teleport_witch(world.get_enemies()[0].global_position + Vector3(0, 0, 2.5))
	world.get_camera().snap()
	for i: int in 40:
		if world.trigger_encounter(world.get_enemies()[0]):
			break
		await _seconds(0.1)
	await _seconds(5.0)
	await host.shot("edge_fight")


## Loads the first room of a run whose layout has what [param wanted] looks for; returns where that is.
func _find(world: RoomWorld, wanted: Callable) -> Vector3:
	var run_seed: int = RUN_SEED
	while run_seed < RUN_SEED + 8:
		var built_map: MapBuilder.Built = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, run_seed)
		for node: MapNodeData in built_map.map.nodes:
			var next: Array[MapNodeData] = built_map.map.get_next_nodes(node.id)
			var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), run_seed) if node.recipe != null else null
			if built == null:
				continue
			world.load_layout(built.layout, node, next, null)
			world.enemies_move = false
			world.set_exploring(false)
			var found: Node3D = wanted.call(world)
			if found != null:
				return found.global_position
		run_seed += 1
	return Vector3.INF


func _part_rooms() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	for kind: MapNodeData.Kind in [MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.CAULDRON]:
		var at: Vector3 = await _find(world, func(w: RoomWorld) -> Node3D:
			return w.get_centrepiece() if w.get_centrepiece() != null and w.get_centrepiece().kind == kind else null)
		var kind_name: String = MapNodeData.Kind.keys()[kind].to_lower()
		await _view(world, at + Vector3(-1.4, 0, 1.4), "room_%s" % kind_name)
		world.get_centrepiece().set_spent(true)
		await _seconds(0.3)
		await host.shot("room_%s_spent" % kind_name)
	var paper: Vector3 = await _find(world, func(w: RoomWorld) -> Node3D:
		var found: Array[Node] = w.get_layout().find_children("*paper_lantern", "", true, false)
		return found[0] as Node3D if not found.is_empty() else null)
	await _view(world, paper + Vector3(1.0, 0, 1.0), "room_paper_lantern")


func _part_final() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var at: Vector3 = await _find(world, func(w: RoomWorld) -> Node3D: return w.get_pentagram())
	for enemy: WorldEnemy in world.get_enemies():
		enemy.visible = false
	await _view(world, at + Vector3(0.6, 0, 1.0), "final_guarded")
	world.get_pentagram().set_active(true)
	await _seconds(0.3)
	await host.shot("final_open")


func _part_prologue() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var none: Array[MapNodeData] = []
	world.load_room(load("res://data/dungeon/unique_rooms/prologue_room.tscn") as PackedScene, null, none, null)
	world.set_exploring(false)
	world.get_camera().snap()
	await _seconds(0.6)
	await host.shot("prologue")


func _part_home() -> void:
	GameState.start_new_game()
	for id: StringName in [&"bakery", &"shop_front"]:
		SceneRouter.goto(id)
		await _seconds(2.5)
		await host.shot("home_%s" % id)
