extends PlaythroughTest
## Doors taken by walking (real input and physics), not through RoomWorld.enter_door: every edge of the map must
## land in its own room and stay there. Perk rooms put their doors at the same places, and a new room's door
## area used to report the witch at the spot she left, sending her straight on to the room after.

const MOVES: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]

var map_data: DungeonMapData


func before_each() -> void:
	await super.before_each()
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	map_data = DungeonTestSupport.load_map(DungeonTestSupport.seed_with([MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP] as Array[MapNodeData.Kind])).duplicate() as DungeonMapData
	map_data.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)


func after_each() -> void:
	_release()
	await super.after_each()


func _release() -> void:
	for action: StringName in MOVES:
		Input.action_release(action)


## Holds the move keys towards [param target] until the run leaves [param from] (or the frames run out).
func _walk_until_node_changes(dungeon: DungeonRun, target: Vector3, from: StringName, frames: int) -> void:
	for i: int in frames:
		var at: Vector3 = dungeon.get_world().get_witch().global_position
		var dir := Vector2(target.x - at.x, target.z - at.z).normalized()
		_release()
		Input.action_press(&"move_right" if dir.x > 0.0 else &"move_left", absf(dir.x))
		Input.action_press(&"move_down" if dir.y > 0.0 else &"move_up", absf(dir.y))
		await get_tree().physics_frame
		if dungeon.get_run().current_node_id != from:
			break
	_release()


func test_walking_through_any_door_lands_in_the_next_room_and_stays() -> void:
	var edges: Dictionary[String, bool] = {}
	for path: Array in map_data.enumerate_paths():
		var ids: Array = path.map(func(n: MapNodeData) -> StringName: return n.id)
		for i: int in ids.size() - 1:
			var key: String = "%s>%s" % [ids[i], ids[i + 1]]
			if edges.has(key):
				continue
			edges[key] = true
			var run := RunState.start(map_data, GameState.deck, GameState.max_health, 5)
			for j: int in i + 1:
				run.enter_node(ids[j])
			var dungeon: DungeonRun = await open_dungeon(run)
			await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
			var slot: int = slot_to(dungeon, ids[i + 1])
			var guard: WorldEnemy = guard_for(dungeon.get_world(), slot)
			if guard != null:
				await fight(dungeon, guard, true, false)
			var door: ExitDoor = dungeon.get_world().get_door(slot)
			# A door's +z points into the room (a stitched room turns its doors to the way they face): start in front of
			# it and walk in.
			var front: Vector3 = door.global_basis.z.normalized()
			dungeon.get_world().teleport_witch(door.global_position + front * 3.0)
			await get_tree().physics_frame
			await _walk_until_node_changes(dungeon, door.global_position - front * 2.0, ids[i], 240)
			assert_eq(dungeon.get_run().current_node_id, ids[i + 1], "%s: the door leads to the next room" % key)
			for k: int in 30:
				await get_tree().physics_frame
			assert_eq(dungeon.get_run().current_node_id, ids[i + 1], "%s: the witch stays in the new room" % key)
