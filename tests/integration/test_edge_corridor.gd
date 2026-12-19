extends GutTest
## The first edge room is a long corridor (SDD narrative beats, beat 1): the witch spawns at one end and the guard and the
## door are far enough that no screen shape sees them, the guard stays at its post, and a fight at the far end has room.
## Distances come from the room and the camera settings, never pinned.

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const EDGE_ID := &"n0_edge"
## Width / height of the screens the corridor must hide its far end from: the desktop base, a 21:9 monitor, a wide phone.
const ASPECTS: Array[float] = [16.0 / 9.0, 21.0 / 9.0, 19.5 / 9.0, 4.0 / 3.0]

var _world: RoomWorld


func before_each() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var node: MapNodeData = map.get_node_data(EDGE_ID)
	_world = ROOM_WORLD.instantiate() as RoomWorld
	_world.preview_layout = null
	add_child_autofree(_world)
	_world.load_room(node.room, node, map.get_next_nodes(node.id), load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings)
	await wait_physics_frames(3)


func _guard() -> WorldEnemy:
	return _world.get_enemies()[0]


func test_the_guard_and_the_door_are_out_of_sight_at_the_spawn_on_every_screen_shape() -> void:
	var camera: FollowCamera = _world.get_camera()
	var seen: Array[Node3D] = [_guard(), _world.get_door(0)]
	for aspect: float in ASPECTS:
		for thing: Node3D in seen:
			assert_false(RoomLayoutCheck.in_view(camera, thing.global_position, aspect), "%s is out of view at aspect %.2f" % [thing.name, aspect])
			assert_false(RoomLayoutCheck.in_view(camera, thing.global_position + Vector3(0, RoomLayoutCheck.HEAD_HEIGHT, 0), aspect),
					"%s's top is out of view at aspect %.2f" % [thing.name, aspect])


func test_the_corridor_is_long_and_comes_into_view_as_the_witch_walks_up_it() -> void:
	var spawn: Vector3 = _world.get_layout().get_spawn_position()
	var guard: WorldEnemy = _guard()
	assert_gt(spawn.distance_to(guard.global_position), 25.0, "a long walk to the far end")
	# Walking on, the guard shows up before the witch is on top of it (a surprise at the last step would be unfair).
	_world.teleport_witch(guard.global_position + Vector3(0, 0, 8.0))
	assert_true(RoomLayoutCheck.in_view(_world.get_camera(), guard.global_position), "seen from 8 m away")


func test_the_guard_keeps_its_post_while_the_witch_stays_out_of_its_notice() -> void:
	var guard: WorldEnemy = _guard()
	var home: Vector3 = guard.global_position
	var settings: PatrolSettings = guard.get_patrol_settings()
	# Just outside the range it notices her from: it never leaves its post, whatever the time.
	var witch_at: Vector3 = home + Vector3(0, 0, settings.post_aggro_radius + 1.0)
	for i: int in 600:
		guard.tick_patrol(0.05, witch_at, true)
	assert_lt(guard.global_position.distance_to(home), 0.05, "the guard did not move")
	assert_false(guard.is_chasing())


func test_a_chasing_guard_never_goes_beyond_its_leash_and_walks_home() -> void:
	var guard: WorldEnemy = _guard()
	var home: Vector3 = guard.global_position
	var settings: PatrolSettings = guard.get_patrol_settings()
	var witch_at: Vector3 = home + Vector3(0, 0, settings.post_aggro_radius - 0.5)
	var farthest: float = 0.0
	for i: int in 200:
		guard.tick_patrol(0.05, witch_at, true)
		farthest = maxf(farthest, guard.global_position.distance_to(home))
	assert_gt(farthest, 0.0, "it goes for a witch standing in its notice")
	# She runs away down the corridor: it gives up and returns, and is never further than the leash.
	witch_at = home + Vector3(0, 0, 20.0)
	for i: int in 400:
		guard.tick_patrol(0.05, witch_at, true)
		farthest = maxf(farthest, guard.global_position.distance_to(home))
	assert_lte(farthest, settings.leash + 0.1, "never out of place beyond the leash")
	assert_lt(guard.global_position.distance_to(home), 0.3, "back at its post")


func test_the_fight_at_the_far_end_is_staged_in_depth_with_the_witch_in_front() -> void:
	var guard: WorldEnemy = _guard()
	_world.teleport_witch(guard.global_position + Vector3(0, 0, 3.0))
	var plan: FightPlan = _world.plan_fight(guard)
	assert_ne(plan.variant, FightFormation.Variant.NONE, "the far end has room for a staged fight")
	assert_eq(plan.variant, FightFormation.Variant.DEPTH, "the party stands south of the guard, the camera behind it")
