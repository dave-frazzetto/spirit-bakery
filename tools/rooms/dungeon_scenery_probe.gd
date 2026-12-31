extends Node
## Screenshot probe for the dungeon's flat scenery (tools/web_shots, runs invisibly in a web build): the edge fog, the
## gates, the drawn floor, fights, and what the room costs to draw and to build. One part per run (run.mjs stops after
## 100 s), named in the query; add `&touch=1` for touch mode:
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/dungeon_scenery_probe.gd <png prefix> 1920x1080 "?part=edge"
## Parts: edge (the abyss edge room: spawn, the two gates closed and open, a fight), room (a stitched room: spawn,
## corridors, hub, the witch walked into each edge, a fight), gates (a door room entered from the south, west and east,
## tried over several run seeds: gate closed and open), gatefights (the fights with those doors' guards), misc (prologue, the floor with in-memory test tiles, the bakery, load times), one (one view, for other
## screen shapes), biomes (one map level per run, add `&level=` 1, 2, 4, 6 or 7: exploring, a depth fight and a flat-row fight,
## with draw calls), boss (the boss room near its boss, the fight, after the win and resumed),
## summon (the pentagram before he comes, each moment of his coming, the fight, after the win), summonbutton (only the first of it), grass (the tall grass of
## `&level=` 0 (prologue: none, to check), 1, 2 or 3: the witch beside, in and walking through a patch, a fight beside one, draw calls),
## hidden (the ingredient hidden in the grass of `&level=` 1, 2 or 3: its patch before, the witch walking onto it, the pickup).

const SEEDS := 12
const RUN_SEED := 7

var host: Node


func run() -> void:
	var query: String = str(JavaScriptBridge.eval("location.search", true))
	for part: String in ["edge", "room", "gates", "gatefights", "misc", "one", "floors", "biomes", "boss", "summon", "summonbutton", "grass", "hidden"]:
		if (query + "&").contains("part=%s&" % part):
			await call("_part_" + part)


#region Helpers
func _prepare() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _open(payload: Dictionary) -> RoomWorld:
	_prepare()
	SceneRouter.goto(&"dungeon", payload)
	await _seconds(0.3)
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	world.enemies_move = false
	await _seconds(0.8)
	return world


## Stands the witch at [param at] with nothing reacting to her, lets the camera settle and saves a shot.
func _view(world: RoomWorld, at: Vector3, shot_name: String) -> void:
	world.set_exploring(false)
	world.teleport_witch(at)
	world.get_camera().snap()
	await _seconds(0.5)
	await host.shot(shot_name)


## A map and its stitched rooms for run seed [param seed_value]: [node, next nodes, seed] per room.
func _rooms_of(seed_value: int) -> Array:
	var built_map: MapBuilder.Built = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, seed_value)
	var rooms: Array = []
	if built_map == null:
		return rooms
	for node: MapNodeData in built_map.map.nodes:
		if node.recipe != null:
			rooms.append([node, built_map.map.get_next_nodes(node.id), seed_value])
	return rooms


func _load_room(world: RoomWorld, room: Array) -> bool:
	var node: MapNodeData = room[0]
	var next: Array[MapNodeData] = []
	next.assign(room[1])
	var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), int(room[2]))
	if built == null:
		return false
	world.load_layout(built.layout, node, next, null)
	world.enemies_move = false
	world.set_exploring(false)
	return true


func _floor_rects(world: RoomWorld) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for found: Node in world.get_layout().find_all(GroundPatch):
		var patch := found as GroundPatch
		if not patch.planks and patch.global_position.y < 0.005:
			var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
			var box: AABB = patch.global_transform * AABB(-half, half * 2.0)
			rects.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return rects


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


## A spot [param step_in] metres inside the floor's edge that faces [param outward] (a unit step on the ground), the
## one farthest from any enemy.
func _edge_spot(world: RoomWorld, outward: Vector2, step_in: float = 1.6) -> Vector3:
	var floors: Array[Rect2] = _floor_rects(world)
	var on_floor: Callable = func(p: Vector2) -> bool:
		return floors.any(func(r: Rect2) -> bool: return r.has_point(p))
	var across := Vector2(outward.y, outward.x) * 2.5
	var best := Vector3.INF
	var most: float = -1.0
	for rect: Rect2 in floors:
		var centre: Vector2 = rect.get_center()
		var edge: Vector2 = centre + outward * (rect.size * 0.5)
		for along: float in [-0.3, 0.0, 0.3]:
			var on_edge: Vector2 = edge + Vector2(outward.y, outward.x).abs() * rect.size * along
			var at: Vector2 = on_edge - outward * step_in
			if on_floor.call(on_edge + outward * 1.0) or not [at, at + across, at - across].all(on_floor):
				continue
			var clear: float = 20.0
			for enemy: WorldEnemy in world.get_enemies():
				clear = minf(clear, enemy.global_position.distance_to(_ground(at)))
			if clear > most:
				most = clear
				best = _ground(at)
	return best


## Walks the witch with the real input into the edge facing [param side] and prints where she stopped.
func _walk_into(world: RoomWorld, side: Vector2, action: StringName, shot_name: String) -> void:
	var from: Vector3 = _edge_spot(world, side, 1.8)
	if from == Vector3.INF:
		print("no place to walk into side ", side)
		return
	world.teleport_witch(from)
	world.set_exploring(true)
	Input.action_press(action)
	await _seconds(1.5)
	Input.action_release(action)
	print("%s: walked from %s, stopped at %s" % [shot_name, from, world.get_witch().global_position])
	world.set_exploring(false)
	world.get_camera().snap()
	await _seconds(0.4)
	await host.shot(shot_name)


func _fight(world: RoomWorld, enemy: WorldEnemy, shot_name: String) -> void:
	world.set_exploring(true)
	# South of the enemy when there is floor there, else beside or north of it; never inside a wall.
	var from: Vector3 = enemy.global_position * Vector3(1, 0, 1)
	for offset: Vector3 in [Vector3(0, 0, 2.5), Vector3(-2.5, 0, 0), Vector3(2.5, 0, 0), Vector3(0, 0, -2.5)]:
		if _floor_rects(world).any(func(r: Rect2) -> bool:
				return r.grow(-1.0).has_point(Vector2(from.x + offset.x, from.z + offset.z))):
			from += offset
			break
	world.teleport_witch(from)
	world.get_camera().snap()
	for i: int in 40:
		if world.is_boss_waiting() and enemy.role == RoomRules.Role.BOSS:
			world.use_pentagram()
			await _seconds(5.0)
			break
		# Refused while the room's grace period runs.
		if world.trigger_encounter(enemy):
			break
		await _seconds(0.1)
	await _seconds(5.0)
	print("%s: depth %s" % [shot_name, world.get_fight_plan() != null and world.get_fight_plan().is_depth()])
	await host.shot(shot_name)


func _counts(label: String) -> void:
	await _seconds(0.4)
	await RenderingServer.frame_post_draw
	print("%s: draw calls %d, objects %d, primitives %d" % [label,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
#endregion


func _part_edge() -> void:
	var world: RoomWorld = await _open({})
	await host.shot("edge_spawn")
	var doors: Array[ExitDoor] = world.get_doors()
	var at: Vector3 = (doors[0].global_position + doors[doors.size() - 1].global_position) * 0.5 + Vector3(0, 0, 4.5)
	var enemy: WorldEnemy = world.get_enemies()[0]
	enemy.visible = false
	await _view(world, at, "edge_gates_closed")
	enemy.visible = true
	await _fight(world, enemy, "edge_fight")
	world = await _open({})
	for found: WorldEnemy in world.get_enemies():
		world.finish_fight(found, true)
	await _view(world, at, "edge_gates_open")


func _part_room() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	await host.shot("room_spawn")
	await _counts("room spawn")
	var enemies: Array[WorldEnemy] = world.get_enemies()
	if not enemies.is_empty():
		await _fight(world, enemies[0], "room_fight")
	world = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	# Corridors and the hub: the longest narrow floor each way and the largest floor, over one map's rooms.
	var best: Dictionary = {"corridor_ew": [0.0], "corridor_ns": [0.0], "hub": [0.0]}
	for room: Array in _rooms_of(RUN_SEED):
		if not _load_room(world, room):
			continue
		for r: Rect2 in _floor_rects(world):
			var found: Dictionary = {"hub": r.get_area()}
			if r.size.y >= 2.0 and r.size.y <= 6.0 and r.size.x >= r.size.y * 1.5:
				found["corridor_ew"] = r.size.x
			if r.size.x >= 2.0 and r.size.x <= 6.0 and r.size.y >= r.size.x * 1.5:
				found["corridor_ns"] = r.size.y
			for key: String in found:
				if float(found[key]) > float(best[key][0]):
					best[key] = [found[key], room, r.get_center()]
	for key: String in best:
		if (best[key] as Array).size() < 3:
			print("no floor for ", key)
			continue
		_load_room(world, best[key][1])
		await _view(world, _ground(best[key][2]), "room_%s" % key)
		await _counts(key)
	_load_room(world, _rooms_of(RUN_SEED)[0])
	await _walk_into(world, Vector2.DOWN, &"move_down", "room_near_edge")
	await _walk_into(world, Vector2.UP, &"move_up", "room_far_edge")
	await _walk_into(world, Vector2.LEFT, &"move_left", "room_west_edge")
	await _walk_into(world, Vector2.RIGHT, &"move_right", "room_east_edge")
	for found: Node in world.get_layout().find_all(WallBlock):
		var wall := found as WallBlock
		if wall.size.x >= 1.0 and wall.size.z >= 1.0:
			await _view(world, wall.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 1.4), "room_pillar")
			break


## The first door room entered from each side over several run seeds: way -> [room, middle of its floor, door, guard]
## (ground positions).
func _door_rooms() -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	var names: Dictionary[int, String] = {SectionInfo.Dir.SOUTH: "south", SectionInfo.Dir.WEST: "west", SectionInfo.Dir.EAST: "east"}
	for seed_value: int in range(1, SEEDS + 1):
		for room: Array in _rooms_of(seed_value):
			var node: MapNodeData = room[0]
			var planned: RoomPlanner.Planned = RoomPlanner.plan(node, (room[1] as Array).size(), seed_value)
			if planned == null:
				continue
			for p: RoomPlan.Placed in planned.plan.placed:
				for door: SectionInfo.Door in p.info.doors:
					var way: String = names[p.info.sockets[0].dir]
					if not found.has(way):
						found[way] = [room, p.world(p.info.floors[0].get_center()), p.world(door.pos), p.world(door.guard_pos)]
		if found.size() == names.size():
			break
	print("door rooms found: ", found.keys())
	return found


func _part_gates() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var rooms: Dictionary[String, Array] = _door_rooms()
	for way: String in rooms:
		if not _load_room(world, rooms[way][0]):
			continue
		await _view(world, _ground(rooms[way][1]), "gate_from_%s_closed" % way)
		for door: ExitDoor in world.get_doors():
			door.set_open(true)
		await _seconds(0.3)
		await host.shot("gate_from_%s_open" % way)
		await _view(world, _ground(rooms[way][2]) + Vector3(0, 0, 1.4), "gate_from_%s_icon" % way)


func _part_gatefights() -> void:
	var rooms: Dictionary[String, Array] = _door_rooms()
	for way: String in rooms:
		var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
		if not _load_room(world, rooms[way][0]):
			continue
		for enemy: WorldEnemy in world.get_enemies():
			if _ground(rooms[way][3]).distance_to(enemy.global_position * Vector3(1, 0, 1)) < 0.5:
				await _fight(world, enemy, "gate_fight_from_%s" % way)
				break


func _part_misc() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var room: Array = _rooms_of(RUN_SEED)[0]
	_load_room(world, room)
	world.get_camera().snap()
	await _seconds(0.5)
	await host.shot("floor_stone")
	world.set_floor_tiles(_test_tiles())
	await _seconds(0.5)
	print("test tiles active: ", world.get_floor_dressing().is_active())
	await host.shot("floor_test_tiles")
	await _counts("floor test tiles")
	var edge: Vector3 = _edge_spot(world, Vector2.DOWN, 2.0)
	if edge != Vector3.INF:
		await _view(world, edge, "floor_test_tiles_near_edge")
	world.set_floor_tiles(FloorTileSet.new())
	print("empty set active: ", world.get_floor_dressing().is_active())

	var prologue := load("res://data/dungeon/unique_rooms/prologue_room.tscn") as PackedScene
	var none: Array[MapNodeData] = []
	world.load_room(prologue, null, none, null)
	world.set_exploring(false)
	world.get_camera().snap()
	await _seconds(0.6)
	await host.shot("prologue")

	var worst: float = 0.0
	for other: Array in _rooms_of(RUN_SEED):
		var from: int = Time.get_ticks_usec()
		if _load_room(world, other):
			worst = maxf(worst, (Time.get_ticks_usec() - from) / 1000.0)
	print("build and load of each room: worst %.1f ms" % worst)
	SceneRouter.goto(&"bakery")
	await _seconds(1.5)
	await host.shot("bakery")


## One shot of the same room per floor group of the real tile set.
func _part_floors() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	_load_room(world, _rooms_of(RUN_SEED)[0])
	world.get_camera().snap()
	var real: FloorTileSet = world.floor_tiles
	for group: FloorTileGroup in real.groups:
		var only: FloorTileSet = real.duplicate() as FloorTileSet
		var groups: Array[FloorTileGroup] = [group]
		only.groups = groups
		world.set_floor_tiles(only)
		await _seconds(0.5)
		await host.shot("floor_%s" % group.id)
	world.set_floor_tiles(real)


func _part_one() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true})
	_load_room(world, _rooms_of(RUN_SEED)[0])
	world.get_camera().snap()
	await _seconds(0.6)
	await host.shot("one")


## One biome per run (run.mjs stops after 100 s): the room of map level `&level=` exploring, then in a depth fight and
## in a flat-row fight, each with its draw calls.
func _part_biomes() -> void:
	var level: int = _level()
	var payload: Dictionary = {DungeonRun.KEY_MAP_SEED: RUN_SEED}
	if level > 1:
		payload[SceneRouter.KEY_SKIP_TO_LEVEL] = level
	var label: String = "level%d" % level
	for row: bool in [false, true]:
		var world: RoomWorld = await _open(payload)
		if not row:
			print("%s: biome %s" % [label, world.get_biome().id if world.get_biome() != null else &"none"])
			world.get_camera().snap()
			await _counts("%s explore" % label)
			await host.shot("%s_explore" % label)
		if world.get_enemies().is_empty():
			print("%s: no enemy to fight" % label)
			return
		var usual: FightLayoutSettings = world.fight_layout
		if row:
			var flat: FightLayoutSettings = (usual if usual != null else FightLayoutSettings.new()).duplicate() as FightLayoutSettings
			flat.depth_enabled = false
			world.fight_layout = flat
		var shot_name: String = "%s_fight_%s" % [label, "row" if row else "depth"]
		await _fight(world, _boss_or_first(world), shot_name)
		await _counts(shot_name)
		world.fight_layout = usual


## The map level the query asks for (1 without one).
func _level() -> int:
	for pair: String in str(JavaScriptBridge.eval("location.search", true)).trim_prefix("?").split("&"):
		if pair.begins_with("level="):
			return int(pair.trim_prefix("level="))
	return 1


func _part_grass() -> void:
	var level: int = _level()
	var payload: Dictionary = {DungeonRun.KEY_MAP_SEED: RUN_SEED}
	if level > 1:
		payload[SceneRouter.KEY_SKIP_TO_LEVEL] = level
	var world: RoomWorld = await _open(payload)
	if level == 0:
		var none: Array[MapNodeData] = []
		world.load_room(load("res://data/dungeon/unique_rooms/prologue_room.tscn") as PackedScene, null, none, null)
		world.enemies_move = false
		world.get_camera().snap()
		await _seconds(0.6)
	var label: String = "grass%d" % level
	await host.shot("%s_spawn" % label)
	var patches: Array[TallGrassPlan.Patch] = world.get_tall_grass()
	print("%s: %d patches at %s" % [label, patches.size(), patches.map(func(p: TallGrassPlan.Patch) -> Vector2: return p.center)])
	if patches.is_empty():
		return
	# The patch nearest to an enemy, so the fight shows it too.
	var enemy: WorldEnemy = null
	var patch: TallGrassPlan.Patch = patches[0]
	var nearest: float = INF
	for candidate: WorldEnemy in world.get_enemies():
		for other: TallGrassPlan.Patch in patches:
			var away: float = other.center.distance_to(Vector2(candidate.global_position.x, candidate.global_position.z))
			if away < nearest:
				nearest = away
				enemy = candidate
				patch = other
	await _view(world, _ground(patch.center) + Vector3(-patch.radii.x - 0.8, 0, 0), "%s_beside" % label)
	await _view(world, _ground(patch.center), "%s_inside" % label)
	await _counts("%s inside" % label)
	world.teleport_witch(_ground(patch.center) + Vector3(-patch.radii.x - 0.3, 0, 0))
	world.get_camera().snap()
	world.set_exploring(true)
	Input.action_press(&"move_right")
	await _seconds(0.45)
	await host.shot("%s_walking" % label)
	Input.action_release(&"move_right")
	if enemy != null:
		await _fight(world, enemy, "%s_fight" % label)
		await _counts("%s fight" % label)


func _part_hidden() -> void:
	var payload: Dictionary = {}
	if _level() > 1:
		payload[SceneRouter.KEY_SKIP_TO_LEVEL] = _level()
	var world: RoomWorld = null
	# The map's seed is the run's too: open runs until one hides something.
	for i: int in SEEDS:
		payload[DungeonRun.KEY_MAP_SEED] = RUN_SEED + i
		world = await _open(payload)
		if world.get_hidden_ingredient() != null:
			break
	var hidden: HiddenIngredient = world.get_hidden_ingredient()
	if hidden == null:
		print("hidden: nothing hidden in %d runs" % SEEDS)
		return
	# No "New ingredient discovered" over the shots.
	GameState.discovered_ingredients.append(hidden.ingredient.id)
	var at: Vector3 = hidden.global_position
	print("hidden: %s at %s" % [hidden.ingredient.id, at])
	for enemy: WorldEnemy in world.get_enemies():
		enemy.vanish()
	await _view(world, at + Vector3(-3.0, 0, 0), "hidden_before")
	world.teleport_witch(at + Vector3(-1.2, 0, 0))
	world.get_camera().snap()
	world.set_exploring(true)
	Input.action_press(&"move_right")
	for i: int in 200:
		if hidden.taken:
			break
		await get_tree().process_frame
	Input.action_release(&"move_right")
	print("hidden: taken %s, the witch %.2f m from it" % [hidden.taken, world.get_witch().global_position.distance_to(at)])
	await host.shot("hidden_found")
	await _seconds(0.35)
	await host.shot("hidden_flight")
	await _seconds(1.5)
	await host.shot("hidden_after")
	print("hidden: pantry %s" % GameState.ingredients)


## The boss where the room has one, else the first enemy.
func _boss_or_first(world: RoomWorld) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == RoomRules.Role.BOSS:
			return enemy
	return world.get_enemies()[0]


## The pentagram with nobody there, and its button: on it, and seen from the way in.
func _part_summonbutton() -> void:
	await _before_summon()


func _before_summon() -> RoomWorld:
	var world: RoomWorld = await _open({DungeonRun.KEY_MAP_SEED: RUN_SEED, SceneRouter.KEY_SKIP_TO_LEVEL: 7})
	var at: Vector3 = world.get_pentagram().global_position
	await _view(world, at + Vector3(0, 0, 9.0), "summon_0_from_afar")
	world.teleport_witch(at + Vector3(-0.6, 0, 1.4))
	world.set_exploring(true)
	await _seconds(1.0)
	await _still("summon_1_button")
	return world


## What is on screen now, with the game standing still for the picture.
func _still(shot_name: String) -> void:
	get_tree().paused = true
	await host.shot(shot_name)
	get_tree().paused = false


## The boss comes up out of the pentagram, moment by moment ([BossSummonSettings]).
func _part_summon() -> void:
	var world: RoomWorld = await _before_summon()
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	var summon: BossSummonSettings = world.boss_summon
	world.use_pentagram()
	var clock: Tween = world.create_tween()
	clock.tween_interval(60.0)
	var moments: Dictionary[String, float] = {
		"summon_2_circle": summon.circle_at + summon.circle_seconds * 0.6,
		"summon_3_half_risen": summon.rise_at + summon.rise_seconds * 0.5,
		"summon_4_shake": summon.risen_at() + summon.shake_seconds * 0.15,
	}
	for moment: String in moments:
		while clock.get_total_elapsed_time() < moments[moment]:
			await get_tree().process_frame
		print("%s at %.2f s, camera offset %s" % [moment, clock.get_total_elapsed_time(), world.get_camera().v_offset])
		await _still(moment)
	while dungeon.get_state() != DungeonRun.State.COMBAT:
		await get_tree().process_frame
	print("the fight is on after %.2f s" % clock.get_total_elapsed_time())
	await _seconds(1.5)
	await _still("summon_5_fight")
	(dungeon.get_combat_overlay() as CombatScene).finish(true)
	for i: int in 900:
		await get_tree().process_frame
		if dungeon.get_state() == DungeonRun.State.REWARD and i % 30 == 0:
			dungeon.get_reward_picker().choose(0)
		if dungeon.get_state() == DungeonRun.State.EXPLORING:
			break
	world.teleport_witch(world.get_pentagram().global_position + Vector3(-0.6, 0, 1.4))
	# The first Substance of the save is shown first.
	await _seconds(8.0)
	await _still("summon_6_beaten")


## The boss room round its boss (level 7): exploring beside him, the win, the dark gone after it and on a resume.
func _part_boss() -> void:
	var payload: Dictionary = {DungeonRun.KEY_MAP_SEED: RUN_SEED, SceneRouter.KEY_SKIP_TO_LEVEL: 7}
	var world: RoomWorld = await _open(payload)
	var boss: WorldEnemy = _boss_or_first(world)
	var at: Vector3 = boss.global_position * Vector3(1, 0, 1)
	await _view(world, at + Vector3(0, 0, 4.2), "boss_near")
	await _counts("boss near")
	await _view(world, at + Vector3(-7.5, 0, 2.5), "boss_side")
	await _view(world, at + Vector3(0, 0, 9.0), "boss_far")
	await _fight(world, boss, "boss_fight")
	world.finish_fight(boss, true)
	world.release_camera(0.5)
	await _seconds(1.2)
	await host.shot("boss_lifting")
	await _seconds(2.0)
	await _view(world, at + Vector3(0, 0, 4.2), "boss_beaten")
	var state: Dictionary = world.snapshot_state()
	world = await _open(payload)
	world.restore_state(state)
	await _view(world, at + Vector3(0, 0, 4.2), "boss_resumed")
	print("resumed darkness %.2f" % world.get_boss_gloom().get_darkness())


#region Test tiles (coded here, never saved: only to see the floor system work)
func _tile(id: StringName, fill: Color, line: Color, transparent: bool, salt: int) -> SceneryArt:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0) if transparent else fill)
	for i: int in 60:
		image.fill_rect(Rect2i(rng.randi_range(2, 28), rng.randi_range(2, 28), 2, 2), line if transparent else fill.lightened(0.15))
	if not transparent:
		image.fill_rect(Rect2i(0, 0, 32, 1), line)
		image.fill_rect(Rect2i(0, 0, 1, 32), line)
	var art := SceneryArt.new()
	art.id = id
	art.texture = ImageTexture.create_from_image(image)
	return art


func _test_tiles() -> FloorTileSet:
	var tiles := FloorTileSet.new()
	var base: Array[SceneryArt] = [
		_tile(&"test_a", Color(0.55, 0.5, 0.65), Color(0.15, 0.1, 0.2), false, 1),
		_tile(&"test_b", Color(0.45, 0.55, 0.65), Color(0.15, 0.1, 0.2), false, 2),
		_tile(&"test_c", Color(0.6, 0.45, 0.55), Color(0.15, 0.1, 0.2), false, 3),
	]
	var group := FloorTileGroup.new()
	group.tiles = base
	var groups: Array[FloorTileGroup] = [group]
	tiles.groups = groups
	var overlays: Array[SceneryArt] = [_tile(&"test_moss", Color.TRANSPARENT, Color(0.3, 0.8, 0.4), true, 5)]
	tiles.overlays = overlays
	tiles.overlay_chance = 0.12
	return tiles
#endregion
