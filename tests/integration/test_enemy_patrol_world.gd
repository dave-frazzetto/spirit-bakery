extends GutTest
## Enemies that move in a real RoomWorld: a roaming group walks up to a witch it sees and starts the fight, nothing moves
## while movement is off, a wall hides her, and a gate blocker stays put. Hand-built layouts, in-memory encounters.

const ROOM_WORLD := preload("res://features/dungeon/world/room_world.tscn")
const WORLD_ENEMY := preload("res://features/dungeon/world/world_enemy.tscn")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")


func _encounter() -> EncounterData:
	var encounter := EncounterData.new()
	encounter.enemies = [EnemyData.new()] as Array[EnemyData]
	return encounter


## A flat room with the witch's spawn at the origin and one enemy group at (x, 0, 0).
func _layout(enemy_x: float, wall: bool = false, blocker: bool = false) -> RoomLayout:
	var layout := RoomLayout.new()
	var spawn := Marker3D.new()
	spawn.name = RoomLayout.SPAWN_NAME
	layout.add_child(spawn)
	var ground := GroundPatch.new()
	ground.size = Vector2(40, 20)
	layout.add_child(ground)
	var enemy: WorldEnemy = WORLD_ENEMY.instantiate()
	enemy.name = "E1"
	enemy.encounter = _encounter()
	enemy.role = RoomRules.Role.OPTIONAL
	enemy.optional_slot = 0
	enemy.body_size = Vector3(1.6, 2.0, 1.6)
	if blocker:
		enemy.add_to_group(&"blocker")
	enemy.position = Vector3(enemy_x, 0, 0)
	layout.add_child(enemy)
	if wall:
		var block := WallBlock.new()
		block.size = Vector3(0.5, 2.0, 8.0)
		block.position = Vector3(enemy_x / 2.0, 0, 0)
		layout.add_child(block)
	return layout


func _world(layout: RoomLayout, moves: bool) -> RoomWorld:
	var settings: DungeonSettings = SETTINGS.duplicate() as DungeonSettings
	settings.grace_seconds = 0.2
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	var node := MapNodeData.new()
	node.id = &"patrol_test"
	var next: Array[MapNodeData] = []
	world.load_layout(layout, node, next, settings, false)
	world.enemies_move = moves
	world.set_exploring(true)
	return world


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func test_a_roaming_enemy_walks_up_to_a_witch_it_sees_and_starts_the_fight() -> void:
	var world: RoomWorld = _world(_layout(5.0), true)
	watch_signals(world)
	await _frames(420)
	assert_signal_emitted(world, "encounter_triggered", "it came for her")


func test_nothing_moves_while_movement_is_off() -> void:
	var world: RoomWorld = _world(_layout(5.0), false)
	var enemy: WorldEnemy = world.get_layout().find_all(WorldEnemy)[0] as WorldEnemy
	watch_signals(world)
	await _frames(240)
	assert_eq(enemy.position, Vector3(5, 0, 0), "it stands where the layout put it")
	assert_signal_not_emitted(world, "encounter_triggered", "and nothing starts")


func test_a_wall_between_them_hides_the_witch() -> void:
	var world: RoomWorld = _world(_layout(5.0, true), true)
	var enemy: WorldEnemy = world.get_layout().find_all(WorldEnemy)[0] as WorldEnemy
	watch_signals(world)
	await _frames(300)
	assert_signal_not_emitted(world, "encounter_triggered", "she is behind a wall: no chase, no fight")
	assert_false(enemy.is_chasing(), "it is not chasing")
	assert_gt(enemy.position.x, 2.75, "and it never walked through the wall")


func test_a_gate_blocker_stays_where_it_closes_the_way() -> void:
	var world: RoomWorld = _world(_layout(5.0, false, true), true)
	var enemy: WorldEnemy = world.get_layout().find_all(WorldEnemy)[0] as WorldEnemy
	await _frames(240)
	assert_eq(enemy.global_position.x, 5.0, "a blocker does not move")
	assert_eq(enemy.resolved_behavior(), WorldEnemy.Behavior.STILL)


func test_a_roaming_enemy_wanders_off_its_spot_but_stays_near_it() -> void:
	var world: RoomWorld = _world(_layout(14.0), true)
	var enemy: WorldEnemy = world.get_layout().find_all(WorldEnemy)[0] as WorldEnemy
	var moved: bool = false
	var farthest: float = 0.0
	for i: int in 900:
		await get_tree().physics_frame
		var away: float = enemy.global_position.distance_to(Vector3(14, 0, 0))
		moved = moved or away > 0.3
		farthest = maxf(farthest, away)
	assert_true(moved, "it wanders: the witch is too far to bother it")
	assert_lte(farthest, enemy.get_patrol_settings().roam_radius + 0.1, "within its roam radius")
