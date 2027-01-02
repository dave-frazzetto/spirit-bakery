class_name RoomLayoutCheck
extends RefCounted
## Layout checker for room authors (SDD "combat rooms"): loads a room layout through a real [RoomWorld] for a given map
## node and returns the problems it finds (empty = fine). Needs a running SceneTree (a test, or the CLI
## `tests/support/run_layout_check.gd`); headless is fine.
##
## Rules checked: every door that shows a gate stands on the far wall and faces the camera; one used exit door per link
## with exactly one guard each (the final room: one boss, no doors); a perk
## node has a [FeatureSpot] (and gets a centrepiece of its kind), a combat or final node has none; the final room has a
## pentagram, a boss and a well; fights (all guards count as one, plus the optionals; a miniboss den is extra) between [constant MIN_FIGHTS] and
## [constant MAX_FIGHTS]; a gathering spot within [constant SPAWN_SPOT_RADIUS] metres of the spawn; the small
## pentagram at the spawn of the rooms that have one, with nothing in its way ([WayHome]); the layout's well
## spot (stitched rooms) becomes a well; and none of the exit doors, guards, boss, pentagram or feature stands inside the real game camera's
## frustum at the spawn; no solid decoration ([SolidFoot]) stands in an enemy, on a spot or before a gate in use, or closes a way (desktop base window size, walls ignored; feet and head heights both tested).

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const SETTINGS_PATH := "res://data/dungeon/dungeon_settings.tres"
const MIN_FIGHTS: int = 3
const MAX_FIGHTS: int = 7
const SPAWN_SPOT_RADIUS: float = 6.0
## Height above the feet that is tested too (a guard or door whose head peeks into the frame counts as seen).
const HEAD_HEIGHT: float = 2.2


## [param layout_scene]: the room layout; [param node]: the map node it is played at; [param map]: the map the node is
## in (its [code]next[/code] links are resolved there).
static func check(layout_scene: PackedScene, node: MapNodeData, map: DungeonMapData) -> Array[String]:
	if layout_scene == null:
		return ["no room layout"] as Array[String]
	var problems: Array[String] = []
	var settings := load(SETTINGS_PATH) as DungeonSettings
	return _run(func(world: RoomWorld, next: Array[MapNodeData]) -> void: world.load_room(layout_scene, node, next, settings),
			node, map, problems)


## The same checks for a stitched room: [param layout] is what [RoomAssembler] built (the world takes it over).
static func check_stitched(layout: RoomLayout, node: MapNodeData, map: DungeonMapData) -> Array[String]:
	var problems: Array[String] = []
	var settings := load(SETTINGS_PATH) as DungeonSettings
	var well_spot: NodePath = layout.well_spot
	return _run(func(world: RoomWorld, next: Array[MapNodeData]) -> void: world.load_layout(layout, node, next, settings),
			node, map, problems, func(world: RoomWorld, found: Array[String]) -> void:
				if not well_spot.is_empty() and world.get_well() == null:
					found.append("the well spot '%s' did not become a well" % well_spot)
				if well_spot.is_empty() and world.get_well() != null:
					found.append("a well without a well spot"))


static func _run(load_room: Callable, node: MapNodeData, map: DungeonMapData, problems: Array[String],
		extra: Callable = Callable()) -> Array[String]:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		problems.append("no SceneTree to load the room in")
		return problems
	var next: Array[MapNodeData] = map.get_next_nodes(node.id) if map != null else ([] as Array[MapNodeData])
	if next.size() != node.next.size():
		problems.append("node '%s' links to unknown nodes" % node.id)
	var world: RoomWorld = ROOM_WORLD.instantiate() as RoomWorld
	world.preview_layout = null
	tree.root.add_child(world)
	if not world.is_node_ready():
		problems.append("the room world is not ready (call check() from a running scene tree, not during _initialize)")
		tree.root.remove_child(world)
		world.free()
		return problems
	load_room.call(world, next)
	if world.get_layout() == null:
		problems.append("the layout did not load (its root must be a RoomLayout)")
	else:
		_check_doors_and_fights(world, node, next, problems)
		_check_feature(world, null, node, problems)
		_check_final(world, node, problems)
		_check_gathering(world, problems)
		_check_way_home(world, node, problems)
		_check_view(world, node, problems)
		_check_feet(world, problems)
		if extra.is_valid():
			extra.call(world, problems)
	tree.root.remove_child(world)
	world.free()
	return problems


static func _check_doors_and_fights(world: RoomWorld, node: MapNodeData, next: Array[MapNodeData], problems: Array[String]) -> void:
	problems.append_array(door_facing_problems(world.get_layout()))
	var used: Array[ExitDoor] = []
	for door: ExitDoor in world.get_doors():
		if door.is_used():
			used.append(door)
	var expected_doors: int = 0 if node.is_final else next.size()
	if used.size() != expected_doors:
		problems.append("%d exit doors in use, the node has %d links" % [used.size(), expected_doors])
	var guards_by_slot: Dictionary[int, int] = {}
	var bosses: int = 0
	var optionals: int = 0
	var seen_names: Dictionary[StringName, bool] = {}
	for enemy: WorldEnemy in world.get_enemies():
		if seen_names.has(enemy.get_enemy_id()):
			problems.append("two enemies are named '%s' (the node name is the enemy id: rename one)" % enemy.name)
		seen_names[enemy.get_enemy_id()] = true
		match enemy.role:
			RoomRules.Role.GUARD:
				for blocked: int in enemy.blocked_slots():
					guards_by_slot[blocked] = guards_by_slot.get(blocked, 0) + 1
			RoomRules.Role.BOSS:
				bosses += 1
			RoomRules.Role.MINIBOSS:
				pass  # the den's extra fight is on top of the room's fights, checked with the den (RoomPlanCheck)
			_:
				optionals += 1
	var slots_seen: Dictionary[int, bool] = {}
	for door: ExitDoor in used:
		if slots_seen.has(door.slot):
			problems.append("two exit doors share slot %d" % door.slot)
		slots_seen[door.slot] = true
		if door.dead_end:
			continue
		var n: int = guards_by_slot.get(door.slot, 0)
		if n != 1:
			problems.append("exit door slot %d has %d guards (needs exactly one)" % [door.slot, n])
	for slot: int in range(expected_doors):
		if not slots_seen.has(slot):
			problems.append("no exit door for link slot %d" % slot)
	for slot: int in guards_by_slot:
		if guards_by_slot[slot] > 0 and not slots_seen.has(slot) and slot >= 0 and slot < expected_doors:
			problems.append("guard for slot %d but no door" % slot)
	if node.is_final:
		if bosses != 1:
			problems.append("the final room needs exactly one boss (has %d)" % bosses)
		if not guards_by_slot.is_empty():
			problems.append("the final room has no exits: it must not keep door guards")
	elif bosses > 0:
		problems.append("only the final room has a boss")
	var fights: int = (1 if (bosses > 0 or not guards_by_slot.is_empty()) else 0) + optionals
	if fights < MIN_FIGHTS or fights > MAX_FIGHTS:
		problems.append("%d fights (all guards as one + %d optionals), want %d..%d" % [fights, optionals, MIN_FIGHTS, MAX_FIGHTS])


## Doors of [param layout] (in the tree) that show a gate and are not on the far wall facing the camera.
static func door_facing_problems(layout: RoomLayout) -> Array[String]:
	var problems: Array[String] = []
	var grounds: Array[Node] = layout.find_all(GroundPatch)
	for node: Node in layout.find_all(ExitDoor):
		var door := node as ExitDoor
		if not door.has_gate():
			continue
		if door.global_basis.z.normalized().dot(Vector3.BACK) < 0.99:
			problems.append("%s does not face the camera (a door stands on the far, north wall)" % layout.get_path_to(door))
			continue
		for ground: Node in grounds:
			var patch := ground as GroundPatch
			var at: Vector3 = patch.to_local(door.global_position + Vector3.FORWARD)
			if absf(at.x) < patch.size.x * 0.5 and absf(at.z) < patch.size.y * 0.5:
				problems.append("%s is not on the far wall: there is floor behind it" % layout.get_path_to(door))
				break
	return problems


static func _check_feature(world: RoomWorld, layout_scene: PackedScene, node: MapNodeData, problems: Array[String]) -> void:
	var spots: Array[Node] = world.get_layout().find_all(FeatureSpot)
	if node.is_perk():
		if spots.size() != 1:
			problems.append("a %s room needs exactly one FeatureSpot (has %d)" % [node.get_kind_label(), spots.size()])
		var piece: Centrepiece = world.get_centrepiece()
		if piece == null:
			problems.append("no centrepiece was placed")
		elif piece.kind != node.kind:
			problems.append("centrepiece kind %d, the node is kind %d" % [piece.kind, node.kind])
		elif not (piece.get_parent() is FeatureSpot):
			problems.append("the centrepiece is hand-placed: use a FeatureSpot")
	else:
		if not spots.is_empty():
			problems.append("a combat or final room must not have a FeatureSpot")
		if world.get_centrepiece() != null:
			problems.append("a combat or final room must not have a Centrepiece")


static func _check_final(world: RoomWorld, node: MapNodeData, problems: Array[String]) -> void:
	if not node.is_final:
		if world.get_pentagram() != null:
			problems.append("only the final room has a pentagram")
		return
	if world.get_pentagram() == null:
		problems.append("the final room has no pentagram")
	if world.get_well() == null:
		problems.append("the final room has no well")


static func _check_gathering(world: RoomWorld, problems: Array[String]) -> void:
	var spawn: Vector3 = world.get_layout().get_spawn_position() * Vector3(1, 0, 1)
	for spot: GatheringSpot in world.get_gathering_spots():
		if (spot.global_position * Vector3(1, 0, 1)).distance_to(spawn) <= SPAWN_SPOT_RADIUS:
			return
	problems.append("no gathering spot within %.0f m of the spawn" % SPAWN_SPOT_RADIUS)


## Rooms between the first and the final one have the small pentagram where she arrives, and nothing stands on or near it.
static func _check_way_home(world: RoomWorld, node: MapNodeData, problems: Array[String]) -> void:
	var way_home: Pentagram = world.get_way_home()
	if (way_home != null) != WayHome.is_in(node, load(SETTINGS_PATH) as DungeonSettings):
		problems.append("a small pentagram at the spawn: %s, on map level %d" % [way_home != null, node.level])
	if way_home == null:
		return
	var layout: RoomLayout = world.get_layout()
	if _flat(way_home).distance_to(_flat(world.get_witch())) > 0.1:
		problems.append("the small pentagram is not where she arrives")
	var things: Array[Vector2] = []
	for spot: GatheringSpot in world.get_gathering_spots():
		things.append(_flat(spot))
	for enemy: WorldEnemy in world.get_enemies():
		things.append(_flat(enemy))
	for door: ExitDoor in world.get_doors():
		things.append(_flat(door))
	for thing: Node3D in [world.get_centrepiece(), world.get_well()]:
		if thing != null:
			things.append(_flat(thing))
	var covers: Array[Rect2] = []
	for found: Node in layout.find_all(WalkInFind):
		covers.append_array((found as WalkInFind).world_covers())
	for found: Node in layout.find_all(SolidFoot):
		covers.append((found as SolidFoot).world_box())
	for found: Node in layout.find_all(PlaceholderBillboard):
		var drawing := found as PlaceholderBillboard
		var width: float = drawing.block_size.x * drawing.art_scale
		covers.append(Rect2(_flat(drawing) - Vector2(width * 0.5, 0.0), Vector2(width, 0.0)))
	for patch: TallGrassPlan.Patch in world.get_tall_grass():
		for blade: ClusterPlan.Placement in patch.blades + patch.rim:
			covers.append(Rect2(blade.at, Vector2.ZERO))
	var floors: Array[Rect2] = []
	for found: Node in layout.find_all(GroundPatch):
		var patch := found as GroundPatch
		floors.append(Rect2(_flat(patch) - patch.size * 0.5, patch.size))
	var walls: Array[Rect2] = []
	for found: Node in layout.find_all(WallBlock):
		var size := Vector2((found as WallBlock).size.x, (found as WallBlock).size.z)
		walls.append(Rect2(_flat(found as Node3D) - size * 0.5, size))
	problems.append_array(WayHome.problems(_flat(way_home), floors, walls, things, covers))


static func _check_view(world: RoomWorld, node: MapNodeData, problems: Array[String]) -> void:
	var camera: FollowCamera = world.get_camera()
	if camera == null:
		problems.append("no game camera")
		return
	var things: Array[Node3D] = []
	for door: ExitDoor in world.get_doors():
		if door.is_used() and not door.dead_end:
			things.append(door)
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role != RoomRules.Role.OPTIONAL:
			things.append(enemy)
	if world.get_centrepiece() != null:
		things.append(world.get_centrepiece())
	if world.get_pentagram() != null:
		things.append(world.get_pentagram())
	for thing: Node3D in things:
		if in_view(camera, thing.global_position) or in_view(camera, thing.global_position + Vector3(0, HEAD_HEIGHT, 0)):
			problems.append("%s is inside the game camera view at the spawn (put it further away)" % world.get_layout().get_path_to(thing))


static func _check_feet(world: RoomWorld, problems: Array[String]) -> void:
	var layout: RoomLayout = world.get_layout()
	var feet: Array[Rect2] = []
	for node: Node in layout.find_all(SolidFoot):
		var box: Rect2 = (node as SolidFoot).world_box()
		var where: NodePath = layout.get_path_to(node)
		feet.append(box)
		for enemy: WorldEnemy in world.get_enemies():
			var size := Vector2(enemy.body_size.x, enemy.body_size.z)
			if Rect2(_flat(enemy) - size * 0.5, size).intersects(box):
				problems.append("%s stands in the body of %s" % [where, enemy.name])
		for spot: GatheringSpot in world.get_gathering_spots():
			if FindPicker.distance_to([box] as Array[Rect2], _flat(spot)) < 0.9:
				problems.append("%s is in the way of %s" % [where, spot.name])
		for door: ExitDoor in world.get_doors():
			if door.is_used() and SolidPropCheck.gate_lane(_flat(door), _flat(door) + Vector2(0, 1.8), 1.2).intersects(box):
				problems.append("%s stands before the gate %s" % [where, door.name])
	if feet.is_empty():
		return
	var floors: Array[Rect2] = []
	for node: Node in layout.find_all(GroundPatch):
		var patch := node as GroundPatch
		floors.append(Rect2(_flat(patch) - patch.size * 0.5, patch.size))
	var walls: Array[Rect2] = []
	for node: Node in layout.find_all(WallBlock):
		var size := Vector2((node as WallBlock).size.x, (node as WallBlock).size.z)
		walls.append(Rect2(_flat(node as Node3D) - size * 0.5, size))
	for find: Node in layout.find_all(WalkInFind):
		walls.append_array((find as WalkInFind).world_boxes())
	var bare := WalkGrid.new(floors, walls)
	var dressed := WalkGrid.new(floors, walls + feet)
	var spawn: Vector3 = layout.get_spawn_position()
	if not bare.flood(Vector2(spawn.x, spawn.z)) or not dressed.flood(Vector2(spawn.x, spawn.z)):
		problems.append("the spawn is not on walkable ground")
	elif dressed.largest_cut_off(bare) > SolidPropCheck.POCKET_CELLS:
		problems.append("the solid decorations close a way")


static func _flat(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)


## True when [param point] is in the frustum of [param camera] at the project's base window size (the camera's own
## viewport may be smaller or differently shaped: the lens is the game's, the aspect the desktop base size).
## [param aspect] > 0 tests another screen shape (width / height: a 21:9 monitor, a wide phone) with the same lens.
static func in_view(camera: Camera3D, point: Vector3, aspect: float = 0.0) -> bool:
	var base := Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	if aspect > 0.0:
		base = Vector2(aspect, 1.0)
	var local: Vector3 = camera.global_transform.affine_inverse() * point
	var depth: float = -local.z
	if depth <= camera.near or depth >= camera.far:
		return false
	var tan_v: float = tan(deg_to_rad(camera.fov) * 0.5)
	var tan_h: float = tan_v * base.x / base.y
	return absf(local.x) <= depth * tan_h and absf(local.y) <= depth * tan_v
