extends Node
## Screenshot probe for the walls and giant pillars inside the dungeon's rooms (tools/web_shots, runs invisibly in a
## web build). One part per run, named in the query:
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/inner_walls_probe.gd <png prefix> 1920x1080 "?part=rooms"
## Parts: rooms (several rooms at their spawn, middle and beside a pillar, with what each costs to draw), walls (long runs
## both ways and corners), sight (the witch behind a pillar and away again, an enemy and a gathering spot behind one),
## short (a room with every pillar broken off low), fights (the fights nearest to a pillar), one (one pillar, for other screen shapes), other (bakery, shop, prologue).

const RUN_SEED := 7
const ROOMS := 5
const FIGHTS := 3

var host: Node


func run() -> void:
	var query: String = str(JavaScriptBridge.eval("location.search", true))
	for part: String in ["rooms", "walls", "sight", "fights", "one", "short", "other"]:
		if (query + "&").contains("part=%s&" % part):
			await call("_part_" + part)


#region Helpers
func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _open() -> RoomWorld:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	await _seconds(0.3)
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	world.enemies_move = false
	await _seconds(0.5)
	return world


## The stitched rooms of the run seed's map: [node, next nodes].
func _rooms() -> Array:
	var built: MapBuilder.Built = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, RUN_SEED)
	var rooms: Array = []
	for node: MapNodeData in built.map.nodes:
		if node.recipe != null:
			rooms.append([node, built.map.get_next_nodes(node.id)])
	return rooms


func _load_room(world: RoomWorld, room: Array) -> void:
	var node: MapNodeData = room[0]
	var next: Array[MapNodeData] = []
	next.assign(room[1])
	world.load_layout(RoomBuilder.build(node, next.size(), RUN_SEED).layout, node, next, null)
	world.enemies_move = false
	world.set_exploring(false)


## The footprints (x, z) of the loaded room's pillars.
func _pillars(world: RoomWorld) -> Array[Rect2]:
	return _walls(world, func(s: Vector3) -> bool: return s.x >= 1.0 and s.z >= 1.0)


func _walls(world: RoomWorld, wanted: Callable) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for found: Node in world.get_layout().find_all(WallBlock):
		var wall := found as WallBlock
		if wanted.call(wall.size):
			var at := Vector2(wall.global_position.x, wall.global_position.z)
			var size := Vector2(wall.size.x, wall.size.z)
			rects.append(Rect2(at - size * 0.5, size))
	return rects


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


## Stands the witch at [param at] with nothing reacting to her, lets the camera and the fades settle and saves a shot.
func _view(world: RoomWorld, at: Vector2, shot_name: String) -> void:
	world.set_exploring(false)
	world.teleport_witch(_ground(at))
	world.get_camera().snap()
	await _seconds(1.0)
	await host.shot(shot_name)
	print("%s: draw calls %d, primitives %d, fps %d" % [shot_name,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Engine.get_frames_per_second())])
#endregion


func _part_rooms() -> void:
	var world: RoomWorld = await _open()
	var rooms: Array = _rooms()
	for i: int in mini(ROOMS, rooms.size()):
		_load_room(world, rooms[i])
		var spawn: Vector3 = world.get_layout().get_spawn_position()
		await _view(world, Vector2(spawn.x, spawn.z), "room%d_spawn" % i)
		var pillars: Array[Rect2] = _pillars(world)
		print("room %d %s: %d pillars" % [i, (rooms[i][0] as MapNodeData).id, pillars.size()])
		if pillars.size() >= 2:
			await _view(world, (pillars[0].get_center() + pillars[1].get_center()) * 0.5, "room%d_between" % i)
			await _view(world, pillars[-1].get_center() + Vector2(1.6, 1.6), "room%d_beside" % i)


func _part_walls() -> void:
	var world: RoomWorld = await _open()
	var done: Dictionary[String, bool] = {}
	for room: Array in _rooms():
		_load_room(world, room)
		var inner: Array[Rect2] = _inner(world)
		for rect: Rect2 in inner:
			var pair: bool = inner.any(func(other: Rect2) -> bool:
					return other != rect and other.size == rect.size and other.grow(0.01).intersects(rect))
			var kind: String = "ew" if rect.size.x > rect.size.y else "ns"
			var key: String = "%s_%s" % [kind, "pair" if pair else "thin"]
			if maxf(rect.size.x, rect.size.y) < 3.0 or done.has(key):
				continue
			done[key] = true
			await _view(world, rect.get_center() + (Vector2(0, 1.3) if kind == "ew" else Vector2(1.6, 0.5)), "wall_" + key)
			await _view(world, rect.get_center() + (Vector2(0, -1.0) if kind == "ew" else Vector2(-1.6, 0.5)), "wall_%s_far" % key)


## The walls with floor all round them.
func _inner(world: RoomWorld) -> Array[Rect2]:
	var walls: Array[Rect2] = _walls(world, func(_s: Vector3) -> bool: return true)
	var inner: Array[Rect2] = []
	for i: int in EdgeFogPlan.plan(walls, world._floor_rects(), 1.0).inner:
		inner.append(walls[i])
	return inner


func _part_sight() -> void:
	var world: RoomWorld = await _open()
	for room: Array in _rooms():
		_load_room(world, room)
		var pillars: Array[Rect2] = _pillars(world)
		if pillars.is_empty() or world.get_enemies().is_empty() or world.get_gathering_spots().is_empty():
			continue
		var pillar: Rect2 = pillars[0]
		var top: float = pillar.position.y
		var middle: float = pillar.get_center().x
		await _view(world, Vector2(middle, top - 0.6), "witch_behind_close")
		await _view(world, Vector2(middle, top - 2.0), "witch_behind_far")
		await _view(world, Vector2(middle + 2.6, top - 0.6), "witch_away_again")
		var enemy: WorldEnemy = world.get_enemies()[0]
		enemy.global_position = _ground(Vector2(middle, top - 1.2))
		await _view(world, Vector2(middle + 2.6, top + 0.4), "enemy_behind")
		enemy.global_position += Vector3(0, 0, -30)
		var spot: GatheringSpot = world.get_gathering_spots()[0]
		spot.global_position = _ground(Vector2(middle, top - 1.0))
		await _view(world, Vector2(middle - 2.4, top + 0.4), "spot_behind")
		return


func _part_fights() -> void:
	var world: RoomWorld = await _open()
	# [distance, room, enemy name, pillar], the nearest first, one per room.
	var found: Array = []
	for room: Array in _rooms():
		_load_room(world, room)
		var best: Array = []
		for enemy: WorldEnemy in world.get_enemies():
			for pillar: Rect2 in _pillars(world):
				var d: float = pillar.get_center().distance_to(Vector2(enemy.global_position.x, enemy.global_position.z))
				if best.is_empty() or d < float(best[0]):
					best = [d, room, enemy.name, pillar]
		if not best.is_empty():
			found.append(best)
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i: int in mini(FIGHTS, found.size()):
		world = await _open()
		_load_room(world, found[i][1])
		for enemy: WorldEnemy in world.get_enemies():
			if enemy.name != found[i][2]:
				continue
			var pillar: Rect2 = found[i][3]
			var at := Vector2(enemy.global_position.x, enemy.global_position.z)
			world.teleport_witch(_ground(at + (pillar.get_center() - at).normalized().orthogonal() * 1.8))
			world.set_exploring(true)
			world.get_camera().snap()
			for attempt: int in 40:
				# Refused while the room's grace period runs.
				if world.trigger_encounter(enemy):
					break
				await _seconds(0.1)
			await _seconds(5.0)
			await host.shot("fight%d" % i)
			print("fight%d: pillar %.1f m from the enemy, depth %s" % [i, found[i][0], world.get_fight_plan().is_depth()])
			break


func _part_one() -> void:
	await _part_one_in(await _open(), "one")


func _part_one_in(world: RoomWorld, prefix: String) -> void:
	for room: Array in _rooms():
		_load_room(world, room)
		var pillars: Array[Rect2] = _pillars(world)
		if pillars.size() < 2:
			continue
		await _view(world, pillars[0].get_center() + Vector2(1.8, 0.5), prefix + "_beside")
		await _view(world, pillars[0].get_center() + Vector2(0, 2.2), prefix + "_front")
		return


func _part_short() -> void:
	var world: RoomWorld = await _open()
	var short_biomes: Array[DungeonBiome] = []
	for biome: DungeonBiome in world.biomes:
		var copy := biome.duplicate() as DungeonBiome
		copy.inner_walls = biome.inner_walls.duplicate() as InnerWallSet
		copy.inner_walls.short_share = 1.0
		short_biomes.append(copy)
	world.biomes = short_biomes
	await _part_one_in(world, "short")


func _part_other() -> void:
	var world: RoomWorld = await _open()
	var none: Array[MapNodeData] = []
	world.load_room(load("res://data/dungeon/unique_rooms/prologue_room.tscn") as PackedScene, null, none, null)
	world.set_exploring(false)
	world.get_camera().snap()
	await _seconds(0.8)
	await host.shot("prologue")
	for scene: StringName in [&"bakery", &"shop_front"]:
		SceneRouter.goto(scene)
		await _seconds(2.0)
		await host.shot(String(scene))
