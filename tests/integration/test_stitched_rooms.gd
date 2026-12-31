extends PlaythroughTest
## Stitched rooms on the real data: every node after the edge (the final room too) builds a room that the layout checker accepts
## through a real RoomWorld (doors, guards, feature, well, fights, a gathering spot at the spawn, nothing important in
## the camera's first view), the same seed gives the same room, and the host plays them.

const EDGE_ID := &"n0_edge"
const SEEDS_PER_NODE := 4


func _stitched_nodes(map: DungeonMapData) -> Array[MapNodeData]:
	var nodes: Array[MapNodeData] = []
	for node: MapNodeData in map.nodes:
		if node.recipe != null:
			nodes.append(node)
	return nodes


func test_the_real_map_stitches_every_room_but_the_edge() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	for node: MapNodeData in map.nodes:
		if node.id == EDGE_ID:
			assert_null(node.recipe, "%s stays hand-made" % node.id)
			assert_not_null(node.room, "%s is a unique room" % node.id)
		else:
			assert_not_null(node.recipe, "%s is stitched" % node.id)
			assert_null(node.room, "%s has no hand-made room: it is stitched only" % node.id)


func test_every_stitched_room_passes_the_layout_check_in_a_real_room_world() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var rooms: int = 0
	var failures: int = 0
	for node: MapNodeData in _stitched_nodes(map):
		for s: int in SEEDS_PER_NODE:
			var built: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), s * 7717 + 3)
			rooms += 1
			if built == null:
				failures += 1
				continue
			var problems: Array[String] = RoomLayoutCheck.check_stitched(built.layout, node, map)
			assert_eq(problems.size(), 0, "%s seed %d: %s" % [node.id, built.seed_value, "; ".join(problems)])
	assert_gt(rooms, 20, "a real sweep")
	assert_eq(failures, 0, "every node and seed builds a room: there is no hand-made room to fall back to")


func test_a_seed_gives_one_room_in_nodes_too() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var node: MapNodeData = _stitched_nodes(map)[0]
	var a: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), 12345)
	var b: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), 12345)
	var c: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), 54321)
	assert_not_null(a)
	assert_eq(a.seed_value, b.seed_value, "the same run seed gives the same room seed")
	assert_eq(_names(a.layout), _names(b.layout), "and the same nodes, named the same")
	assert_ne(a.seed_value, c.seed_value, "another run gives another room")
	for built: RoomBuilder.Built in [a, b, c]:
		built.layout.free()


func _names(layout: Node) -> Array[String]:
	var out: Array[String] = []
	var stack: Array[Node] = [layout]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(String(layout.get_path_to(node)))
		stack.append_array(node.get_children())
	out.sort()
	return out


func test_the_host_plays_a_stitched_room_and_the_debug_menu_can_rebuild_it() -> void:
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	var map: DungeonMapData = DungeonTestSupport.load_map()
	map.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)
	var run: RunState = RunState.start(map, GameState.deck, GameState.max_health, 5)
	var path: Array = map.enumerate_paths()[0]
	assert_true(run.enter_node((path[0] as MapNodeData).id))
	var dungeon: DungeonRun = await open_dungeon(run)
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_eq(dungeon.get_room_seed(), -1, "the edge of the abyss is hand-made")
	assert_false(dungeon.rebuild_room(1), "and cannot be rebuilt")
	var slot: int = slot_to(dungeon, (path[1] as MapNodeData).id)
	await take_door(dungeon, slot)
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	var node: MapNodeData = run.get_current_node()
	assert_not_null(node.recipe, "the next node has a recipe")
	var seed_value: int = dungeon.get_room_seed()
	assert_gte(seed_value, 0, "it is a stitched room")
	assert_eq(dungeon.get_world().get_layout().name, &"StitchedRoom", "built by the assembler")
	var own: bool = false
	for attempt: int in node.recipe.settings.max_attempts:
		own = own or seed_value == RoomSeed.for_node(run.rng.seed, node.id, attempt)
	assert_true(own, "its seed comes from the run seed and the node id")
	var forced: int = -1
	for candidate: int in range(1, 300):
		var probe: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), run.rng.seed, candidate)
		if probe != null:
			probe.layout.free()
			forced = candidate
			break
	assert_gt(forced, 0, "some seed builds a room")
	assert_true(dungeon.rebuild_room(forced), "the debug menu rebuilds it from a seed")
	assert_eq(dungeon.get_room_seed(), forced, "from exactly that seed")
	assert_true(dungeon.rebuild_room(-1), "and back from the node's own seed")
	assert_eq(dungeon.get_room_seed(), seed_value, "which is the same room as before")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)
	# A debug rebuild is part of the saved room: Continue rebuilds that layout, not the node's own.
	assert_true(dungeon.rebuild_room(forced))
	var saved: Dictionary = dungeon.get_world().snapshot_state()
	assert_eq(saved.get("room_seed"), str(forced), "the room's seed is saved with it")


func test_rooms_are_dressed_with_cosmetic_props_that_never_get_in_the_way() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var dressed: int = 0
	for node: MapNodeData in _stitched_nodes(map):
		for run_seed: int in range(1, SEEDS_PER_NODE + 1):
			var built: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), run_seed)
			assert_not_null(built, "%s builds" % node.id)
			if built == null:
				continue
			var layout: RoomLayout = built.layout
			assert_eq(layout.find_all(CosmeticSlot).size(), 0, "%s: no slot markers are left in a built room" % node.id)
			var props: Array[Node] = []
			for billboard: Node in layout.find_all(PlaceholderBillboard):
				if billboard is SceneryPiece:
					# Placed by hand in its section: no pick of the plan, and it takes its look once it is in the tree.
					assert_not_null((billboard as SceneryPiece).get_art(), "%s shows something" % billboard.name)
				else:
					props.append(billboard)
			assert_eq(props.size(), built.plan.cosmetics.size(), "%s: one billboard per picked prop" % node.id)
			dressed += 1 if not props.is_empty() else 0
			var clear: Array[Node3D] = []
			for group: Array in [layout.find_all(GatheringSpot), layout.find_all(WorldEnemy), layout.find_all(ExitDoor)]:
				for thing: Node in group:
					clear.append(thing as Node3D)
			for prop_node: Node in props:
				var prop := prop_node as Node3D
				assert_ne((prop as PlaceholderBillboard).label_text + str((prop as PlaceholderBillboard).texture), "<null>", "%s has a name or a picture" % prop.name)
				for thing: Node3D in clear:
					var apart: float = _ground(prop, layout).distance_to(_ground(thing, layout))
					assert_gt(apart, 1.0, "%s stands clear of %s" % [prop.name, thing.name])
			layout.free()
	assert_gt(dressed, 0, "some rooms of the real map have props")


## Where [param node] stands on the ground, in the frame of [param root] (a layout that is not in the tree has no global
## transforms; sections and their props are only moved, never rotated, apart from doors, which are measured by position).
func _ground(node: Node3D, root: Node) -> Vector2:
	var at := Vector2.ZERO
	var cursor: Node = node
	while cursor != null and cursor != root:
		var as_3d := cursor as Node3D
		if as_3d != null:
			at += Vector2(as_3d.position.x, as_3d.position.z)
		cursor = cursor.get_parent()
	return at


func test_only_the_final_room_holds_the_boss_and_the_pentagram() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var finals: int = 0
	for node: MapNodeData in _stitched_nodes(map):
		for run_seed: int in range(1, 9):
			var built: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), run_seed)
			assert_not_null(built, "%s builds" % node.id)
			if built == null:
				continue
			var layout: RoomLayout = built.layout
			var bosses: int = 0
			for found: Node in layout.find_all(WorldEnemy):
				if (found as WorldEnemy).role == RoomRules.Role.BOSS:
					bosses += 1
			var pentagrams: int = layout.find_all(Pentagram).size()
			if node.is_final:
				finals += 1
				assert_eq(bosses, 1, "%s seed %d: one boss" % [node.id, run_seed])
				assert_eq(pentagrams, 1, "%s seed %d: one pentagram" % [node.id, run_seed])
				assert_not_null(built.plan.boss_encounter, "the boss fight comes from the boss section")
				assert_gt(built.plan.boss_encounter.enemies.size(), 0, "with enemies in it")
			else:
				assert_eq(bosses + pentagrams, 0, "%s seed %d: no boss and no pentagram outside the final room" % [node.id, run_seed])
			layout.free()
	assert_gt(finals, 0, "the final room was built")


func test_every_final_room_has_a_shop_a_well_and_a_boss() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var final: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.is_final:
			final = node
	assert_not_null(final, "the map has a final node")
	assert_true(final.is_perk(), "the final node promises a feature")
	for run_seed: int in range(1, 61):
		var built: RoomBuilder.Built = RoomBuilder.build(final, 0, run_seed)
		assert_not_null(built, "the final room builds for run seed %d" % run_seed)
		if built == null:
			continue
		assert_eq(built.layout.find_all(FeatureSpot).size(), 1, "seed %d: one feature spot (the shop)" % run_seed)
		assert_false(built.layout.well_spot.is_empty(), "seed %d: a well" % run_seed)
		assert_eq(built.layout.find_all(Pentagram).size(), 1, "seed %d: the pentagram" % run_seed)
		built.layout.free()
