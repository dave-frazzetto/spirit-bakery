extends GutTest
## The explorable room world (Explorable Abyss SDD 6-11) driven through its test API:
## every catalog room loads, touching an enemy starts its fight only outside grace,
## a won fight opens its door, gathering spots deplete, the pentagram opens after
## the boss. Expectations come from the room data, never from fixed numbers.

const ROOM_WORLD := preload("res://features/dungeon/world/room_world.tscn")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")


func _node(kind: MapNodeData.Kind, id: String, is_final: bool = false) -> MapNodeData:
	var n := MapNodeData.new()
	n.id = StringName(id)
	n.kind = kind
	n.is_final = is_final
	return n


func _next(count: int) -> Array[MapNodeData]:
	var next: Array[MapNodeData] = []
	var kinds: Array[MapNodeData.Kind] = [MapNodeData.Kind.MINIBOSS, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR]
	for i: int in count:
		next.append(_node(kinds[i % kinds.size()], "next_%d" % i))
	return next


func _world(layout: PackedScene, node: MapNodeData, next: Array[MapNodeData]) -> RoomWorld:
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.load_room(layout, node, next, SETTINGS)
	return world


const MINIBOSS_RECIPE: RoomRecipe = preload("res://data/dungeon/recipes/miniboss_room.tres")
const PERK_RECIPE: RoomRecipe = preload("res://data/dungeon/recipes/perk_room.tres")


## A world in a room stitched from the real recipe of the node's kind (the final node gets the boss hall).
func _world_for(node: MapNodeData, next: Array[MapNodeData]) -> RoomWorld:
	node.recipe = PERK_RECIPE if node.is_perk() else MINIBOSS_RECIPE
	node.level = maxi(node.level, 3)
	var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), 5)
	assert_not_null(built, "a stitched room for %s" % node.id)
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.load_layout(built.layout, node, next, SETTINGS)
	return world


func _skip_grace(world: RoomWorld) -> void:
	world.get_rules().tick(SETTINGS.grace_seconds + 0.1)


## An enemy group of the room with the floor for a depth formation (a guard in a narrow door bay may not have it).
func _depth_enemy(world: RoomWorld) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if world.plan_fight(enemy).is_depth():
			return enemy
	fail_test("no enemy group of the room takes a depth formation")
	return null


## An enemy group whose fight plans as [param variant] (the world's fight layout settings decide what fits).
func _enemy_with(world: RoomWorld, variant: FightFormation.Variant) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if world.plan_fight(enemy).variant == variant:
			return enemy
	fail_test("no enemy group of the room plans as %s" % FightFormation.Variant.keys()[variant])
	return null


func _first(world: RoomWorld, role: RoomRules.Role) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == role:
			return enemy
	return null


func test_every_room_of_the_map_loads() -> void:
	# The unique room (the edge) is a scene; every other node, the final one too, is stitched from its recipe.
	var map: DungeonMapData = DungeonTestSupport.load_map()
	for node: MapNodeData in map.nodes:
		var next: Array[MapNodeData] = map.get_next_nodes(node.id)
		var world: RoomWorld = ROOM_WORLD.instantiate()
		add_child_autofree(world)
		if node.recipe != null:
			var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), 5)
			assert_not_null(built, "%s builds a stitched room" % node.id)
			if built == null:
				continue
			world.load_layout(built.layout, node, next, SETTINGS)
		else:
			assert_not_null(node.room, "%s has a unique room" % node.id)
			world.load_room(node.room, node, next, SETTINGS)
		assert_not_null(world.get_layout(), "%s layout instanced" % node.id)
		assert_true(world.get_rules().is_in_grace(), "%s starts in grace" % node.id)
		assert_almost_eq(world.get_witch().global_position, world.get_layout().get_spawn_position() * Vector3(1, 0, 1),
				Vector3.ONE * 0.01, "%s witch at the spawn" % node.id)
		for enemy: WorldEnemy in world.get_enemies():
			assert_not_null(enemy.encounter, "%s enemy %s has an encounter" % [node.id, enemy.name])
			assert_eq(enemy.get_actors().size(), enemy.encounter.enemies.size(), "one actor per enemy")
		if node.is_final:
			assert_not_null(world.get_pentagram(), "final room has a pentagram")
			assert_not_null(_first(world, RoomRules.Role.BOSS), "final room has a boss")
			assert_true(world.is_boss_waiting(), "he is not there at first")
		if node.is_perk():
			assert_not_null(world.get_centrepiece(), "%s has a centrepiece" % node.id)


func test_touch_starts_fight_only_outside_grace_and_a_win_opens_the_door() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	watch_signals(world)
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
	var optional: WorldEnemy = _first(world, RoomRules.Role.OPTIONAL)
	assert_false(world.trigger_encounter(guard), "grace after room entry ignores touches")
	_skip_grace(world)
	assert_true(world.trigger_encounter(guard))
	assert_signal_emitted_with_parameters(world, "encounter_triggered", [guard])
	assert_false(world.trigger_encounter(optional), "no second fight while one runs")
	assert_false(world.enter_door(guard.door_slot), "door closed while its guard lives")
	world.finish_fight(guard, true)
	assert_false(guard in world.get_enemies(), "beaten guard is gone")
	assert_false(guard.visible)
	assert_true(world.get_door(guard.door_slot).is_open(), "its door opens")
	assert_true(world.get_rules().is_in_grace(), "grace after the fight")
	assert_false(world.trigger_encounter(optional), "grace after a fight ignores touches")
	_skip_grace(world)
	assert_true(world.trigger_encounter(optional))
	world.finish_fight(optional, false)
	assert_true(optional in world.get_enemies(), "a lost fight leaves the enemy")
	assert_true(world.enter_door(guard.door_slot))
	assert_signal_emitted_with_parameters(world, "door_entered", [guard.door_slot])


func test_walking_into_an_enemy_starts_its_fight() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	world.set_exploring(true)
	_skip_grace(world)
	watch_signals(world)
	var optional: WorldEnemy = _first(world, RoomRules.Role.OPTIONAL)
	world.teleport_witch(optional.global_position)
	await wait_physics_frames(3)
	assert_signal_emitted_with_parameters(world, "encounter_triggered", [optional])
	assert_signal_emit_count(world, "encounter_triggered", 1, "one fight only")


func test_keyboard_moves_the_witch_and_obi_follows() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var start: Vector3 = world.get_witch().global_position
	var obi_start: Vector3 = world.get_obi().global_position
	Input.action_press(&"move_up")
	await wait_physics_frames(10)
	assert_almost_eq(world.get_witch().global_position, start, Vector3.ONE * 0.001, "no movement while not exploring")
	world.set_exploring(true)
	await wait_physics_frames(30)
	Input.action_release(&"move_up")
	assert_lt(world.get_witch().global_position.z, start.z - 0.5, "witch walked north")
	assert_ne(world.get_obi().global_position, obi_start, "Obi followed")


func test_a_stitched_room_has_one_used_door_and_one_guard_per_link() -> void:
	for links: int in [1, 2]:
		var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(links))
		var used: int = 0
		for door: ExitDoor in world.get_doors():
			if door.is_used():
				used += 1
		assert_eq(used, links, "one used door per link (%d)" % links)
		var guards: Array[int] = []
		for enemy: WorldEnemy in world.get_enemies():
			if enemy.role == RoomRules.Role.GUARD:
				guards.append(enemy.door_slot)
		guards.sort()
		var expected: Array[int] = []
		for slot: int in links:
			expected.append(slot)
		assert_eq(guards, expected, "one guard per used door")


func test_harvesting_depletes_a_spot() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	watch_signals(world)
	var spot: GatheringSpot = world.get_gathering_spots()[0]
	var presses: int = spot.uses
	for i: int in presses:
		assert_false(spot.is_depleted())
		assert_eq(world.harvest(spot).values(), [1], "press %d gives one ingredient" % i)
	assert_true(spot.is_depleted())
	assert_true(world.harvest(spot).is_empty(), "nothing once depleted")
	assert_signal_emit_count(world, "gathered", presses)


func test_a_gone_spot_is_hidden_walkable_and_stays_gone_on_resume() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var spot: GatheringSpot = world.get_gathering_spots()[0]
	while not spot.is_depleted():
		world.harvest(spot)
	assert_false(spot.visible, "a gone spot is hidden")
	await get_tree().physics_frame
	var snapshot: Dictionary = world.snapshot_state()
	assert_true(world.get_gathering_spots().has(spot), "the node is kept for the save")
	var again: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	again.restore_state(snapshot)
	assert_false(again.get_gathering_spots()[0].visible, "restored gone, with no reaction")


func test_animated_gathering_grants_when_flushed_and_only_once() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	world.animate_gathering = true
	watch_signals(world)
	var spot: GatheringSpot = world.get_gathering_spots()[0]
	var bundle: Dictionary[StringName, int] = world.harvest(spot)
	assert_false(bundle.is_empty())
	assert_signal_emit_count(world, "gathered", 0, "granted when the reaction ends, not at the press")
	assert_eq(world.pending_gathers(), 1)
	if spot.is_depleted():
		assert_true(world.harvest(spot).is_empty(), "a used spot cannot be pressed twice")
	world.flush_gathering()
	assert_signal_emit_count(world, "gathered", 1, "a flush grants it at once")
	assert_eq(get_signal_parameters(world, "gathered")[0], bundle)
	world.flush_gathering()
	assert_signal_emit_count(world, "gathered", 1, "never twice")
	assert_true(world.get_obi().following, "Obi is back on his trail")


func test_the_pentagram_summons_the_boss_and_leads_home_once_he_is_beaten() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.SHOP, "final", true), [])
	watch_signals(world)
	var boss: WorldEnemy = _first(world, RoomRules.Role.BOSS)
	_skip_grace(world)
	assert_false(boss.visible, "nobody there")
	assert_true(world.is_boss_waiting())
	assert_false(world.is_boss_beaten())
	assert_false(world.trigger_encounter(boss), "his place starts no fight")
	assert_true(world.get_pentagram().is_active(), "it looks like the way home")
	assert_true(world.use_pentagram())
	assert_signal_emit_count(world, "pentagram_used", 1)
	assert_eq(world.begin_summon(), boss)
	assert_false(world.get_pentagram().is_active(), "red")
	assert_false(world.use_pentagram(), "it does nothing in his fight")
	await world.play_summon(boss, true)
	assert_true(boss.visible)
	assert_false(world.is_boss_beaten())
	world.finish_fight(boss, true)
	assert_true(world.get_pentagram().is_active())
	assert_true(world.is_boss_beaten())
	assert_true(world.use_pentagram())
	assert_signal_emit_count(world, "pentagram_used", 2)


## Rule: the pentagram is pressed, never stepped on.
func test_the_pentagram_asks_for_a_press() -> void:
	var world: RoomWorld = _final_world()
	watch_signals(world)
	_skip_grace(world)
	world.set_exploring(true)
	world.teleport_witch(world.get_pentagram().global_position)
	await wait_physics_frames(6)
	assert_eq(world.get_interaction(), "go home")
	assert_signal_not_emitted(world, "pentagram_used")
	assert_signal_not_emitted(world, "encounter_triggered", "and nobody is standing there")
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	assert_signal_emit_count(world, "pentagram_used", 1)
	world.teleport_witch(world.get_pentagram().global_position + Vector3(0, 0, 5))
	await wait_physics_frames(6)
	assert_eq(world.get_interaction(), "", "out of reach")


## Rule: he floats up where the pentagram is and fights there; the witch and Obi stand at their places when he is up.
func test_the_summoned_boss_fights_where_he_rose() -> void:
	var world: RoomWorld = _final_world()
	var summon: BossSummonSettings = world.boss_summon.duplicate() as BossSummonSettings
	world.boss_summon = summon
	summon.step_back_at = 0.0
	summon.step_back_seconds = 0.2
	summon.circle_at = 0.0
	summon.rise_at = 0.1
	summon.rise_seconds = 0.3
	summon.dark_at = 0.1
	summon.dark_seconds = 0.2
	_skip_grace(world)
	var at: Vector3 = world.get_pentagram().global_position
	world.teleport_witch(at)
	var boss: WorldEnemy = world.begin_summon()
	await world.play_summon(boss, false)
	await wait_process_frames(3)
	assert_eq(world.get_boss_gloom().get_darkness(), 1.0, "dark round him")
	var witch_at: Vector3 = world.get_witch().global_position
	assert_gt(witch_at.distance_to(at), 2.5, "she stepped back")
	await world.frame_fight(boss, 0.0)
	assert_ne(world.get_fight_variant(), FightFormation.Variant.NONE)
	var actor: PlaceholderBillboard = boss.get_actors()[0]
	assert_almost_eq((actor.global_position - at).slide(Vector3.UP).length(), 0.0, 0.05)
	assert_almost_eq(world.get_witch().global_position.distance_to(witch_at), 0.0, 0.05, "already in her place")
	world.end_fight_staging(true)


## Rule: the boss floats for his whole fight, also a resumed one. His shadow and who spawns beside him are on the floor, his
## badges and the aim follow him, and the camera takes in all of him.
func test_the_boss_floats_through_his_fight() -> void:
	var world: RoomWorld = _final_world()
	var height: float = world.boss_summon.float_height
	var reach: float = world.boss_summon.bob_height + 0.01
	# Resumed: she starts at the room's entrance, the corridor's far end.
	var boss: WorldEnemy = world.begin_fight_now(_first(world, RoomRules.Role.BOSS).get_enemy_id())
	await world.frame_fight(boss, 0.0)
	await wait_process_frames(3)
	var actor: PlaceholderBillboard = boss.get_actors()[0]
	assert_ne(world.get_fight_variant(), FightFormation.Variant.NONE)
	assert_almost_eq((actor.global_position - boss.global_position).slide(Vector3.UP).length(), 0.0, 0.05, "over the pentagram")
	assert_almost_eq(actor.global_position.y, height, reach)
	assert_almost_eq(GroundShadow.of(actor).global_position.y, GroundShadow.HEIGHT, 0.001)
	var stage := world.make_combat_stage(boss) as WorldCombatStage
	var view: Rect2 = world.get_viewport().get_visible_rect()
	var camera: Camera3D = world.get_camera()
	for point: Vector2 in [stage.get_screen_anchor(0), stage.get_feet_anchor(0), stage.get_screen_point(0)]:
		assert_true(view.has_point(point), "in the picture: %s" % point)
	assert_lt(stage.get_feet_anchor(0).y, camera.unproject_position(actor.global_position * Vector3(1, 0, 1)).y, "his feet badges are up with him")
	for in_front: bool in [true, false]:
		stage.add_enemy_actor(stage._enemies.size(), 0, boss.encounter.enemies[0], in_front)
		assert_almost_eq(stage.get_actor(stage._enemies.size() - 1).global_position.y, world.get_witch().global_position.y, 0.01)
	stage.play_death(0, 0.0)
	stage.free_spawned()
	world.finish_fight(boss, false)
	assert_almost_eq(actor.global_position.y, height, reach, "a lost fight leaves him up there")
	world.end_fight_staging(true)


func test_perk_centrepiece_reports_its_kind() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.CAULDRON, "perk"), _next(2))
	watch_signals(world)
	assert_true(world.use_centrepiece())
	assert_signal_emitted_with_parameters(world, "centrepiece_used", [MapNodeData.Kind.CAULDRON])


func test_combat_stage_anchors_follow_the_actors() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	await wait_process_frames(2)
	var stage: CombatStage = world.make_combat_stage(guard)
	assert_true(stage is WorldCombatStage)
	assert_ne(stage.get_screen_anchor(CombatStage.WITCH), Vector2.INF, "witch anchored")
	assert_ne(stage.get_screen_anchor(CombatStage.FAMILIAR), Vector2.INF, "Obi anchored")
	for i: int in guard.encounter.enemies.size():
		assert_ne(stage.get_screen_anchor(i), Vector2.INF, "enemy %d anchored" % i)
	assert_eq(stage.get_screen_anchor(guard.encounter.enemies.size()), Vector2.INF, "no actor beyond the group")
	stage.play_lunge(CombatStage.WITCH, 0, 0.0)
	stage.play_hit(0, 0.0)
	stage.play_death(0, 0.0)
	assert_eq(stage.is_anchor_below(CombatStage.WITCH), true, "the witch's badges always hang below")
	assert_eq(stage.is_anchor_below(CombatStage.FAMILIAR), true, "so do Obi's")
	assert_eq(stage.is_anchor_below(0), false, "enemy intent and health stand above the head")
	assert_true(stage.splits_badges(0), "and what the enemy carries hangs under its feet")
	assert_false(stage.splits_badges(CombatStage.WITCH), "the witch keeps one column")
	var head: Vector2 = stage.get_screen_anchor(0)
	var feet: Vector2 = stage.get_feet_anchor(0)
	assert_true(feet.is_finite())
	assert_lt(head.y, feet.y, "the head column is above the feet column on the screen")
	assert_eq(stage.get_feet_anchor(guard.encounter.enemies.size()), Vector2.INF, "no actor beyond the group")
	await world.release_camera(0.0)
	assert_true(world.get_camera().is_following())
	assert_true(world.get_camera().lens_is_follow(), "the lens is the follow lens again")


func test_a_fight_in_the_open_room_is_staged_in_depth() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	# Not every group has the floor for a depth formation (a guard in a narrow bay does not): stage one that has.
	var guard: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		if world.plan_fight(enemy).is_depth():
			guard = enemy
			break
	assert_not_null(guard, "some enemy group of the room takes a depth formation")
	await world.frame_fight(guard, 0.0)
	assert_true(world.get_fight_plan().is_depth(), "an open spot takes a depth formation")
	var party_z: float = world.get_witch().global_position.z
	for actor: PlaceholderBillboard in guard.get_actors():
		assert_lt(actor.global_position.z, party_z, "every enemy stands north of the party")
	assert_true(world.is_party_turned(), "the party faces away")
	assert_false(world.get_camera().is_following(), "the home shot holds the camera")
	assert_false(world.get_camera().lens_is_follow(), "with its own tilt")
	world.finish_fight(guard, true)
	assert_null(world.get_fight_plan(), "finishing the fight forgets the plan")
	assert_true(world.is_party_turned(), "the party keeps facing away while the camera is still behind it")
	await world.release_camera(0.0)
	assert_false(world.is_party_turned(), "releasing the camera turns the party back")
	assert_true(world.get_camera().lens_is_follow())


func test_finishing_another_enemy_leaves_the_staged_fight_alone() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	var other: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		if enemy != guard:
			other = enemy
	if other == null:
		pending("the room has a single enemy group")
		return
	world.finish_fight(other, false)
	assert_not_null(world.get_fight_plan(), "a refused fight elsewhere does not wipe the staged one")


func test_ending_the_staging_resets_the_camera() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	world.end_fight_staging(true)
	assert_true(world.get_camera().is_following())
	assert_true(world.get_camera().lens_is_follow())
	assert_false(world.is_party_turned())
	assert_eq(world.get_fight_variant(), FightFormation.Variant.NONE)


func test_the_flat_row_keeps_the_old_camera() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var layout := FightLayoutSettings.new()
	layout.depth_enabled = false
	world.fight_layout = layout
	var guard: WorldEnemy = _enemy_with(world, FightFormation.Variant.ROW)
	await world.frame_fight(guard, 0.0)
	assert_eq(world.get_fight_variant(), FightFormation.Variant.ROW)
	assert_false(world.is_party_turned(), "the flat row keeps the party facing the camera")
	assert_true(world.get_camera().lens_is_follow(), "and the follow tilt and field of view")
	var points: Array[Vector3] = []
	for actor: PlaceholderBillboard in world._line_actors(guard):
		points.append(actor.global_position)
		points.append(actor.get_top_global())
	assert_almost_eq(world.get_camera().global_position, world.get_camera().framing_position(points), Vector3.ONE * 0.01)
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	assert_false(stage.is_anchor_below(0), "enemy intent and health stand above the head in the row too")
	assert_true(stage.splits_badges(0), "with the effects under the feet")
	assert_lt(stage.get_screen_anchor(0).y, stage.get_feet_anchor(0).y)


func test_a_spawn_takes_the_first_free_place_and_nobody_moves() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	assert_false(stage.spawn_places.is_empty(), "a depth fight carries spawn places")
	var before: Array[Vector3] = []
	for actor: PlaceholderBillboard in guard.get_actors():
		before.append(actor.global_position)
	stage.add_enemy_actor(guard.get_actors().size(), 0, null)
	var spawned: PlaceholderBillboard = stage.get_actor(guard.get_actors().size())
	assert_not_null(spawned)
	var places: Array[Vector3] = stage.spawn_places
	var on_a_place := false
	for place: Vector3 in places:
		if Vector2(place.x - spawned.global_position.x, place.z - spawned.global_position.z).length() < 0.01:
			on_a_place = true
	assert_true(on_a_place, "the spawn stands on one of the places, in world space")
	assert_true(stage.get_feet_anchor(guard.get_actors().size()).is_finite(), "a spawned enemy gets its feet column anchor")
	assert_true(stage.splits_badges(guard.get_actors().size()), "and split badges")
	for i: int in before.size():
		assert_eq(guard.get_actors()[i].global_position, before[i], "nobody already standing moves")
	stage.free_spawned()


func test_a_spawn_without_places_takes_a_fallen_spot_then_the_row_end() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	assert_true(stage.spawn_places.is_empty(), "no staged fight, no places")
	var count: int = guard.get_actors().size()
	var standing: Array[Vector3] = []
	for actor: PlaceholderBillboard in guard.get_actors():
		standing.append(actor.global_position)
	stage.play_death(0, 0.0)
	stage.add_enemy_actor(count, 0, null)
	var first: PlaceholderBillboard = stage.get_actor(count)
	assert_almost_eq(Vector2(first.global_position.x, first.global_position.z), Vector2(standing[0].x, standing[0].z), Vector2.ONE * 0.001,
			"the first spawn takes the fallen enemy's spot")
	stage.add_enemy_actor(count + 1, 0, null)
	var second: PlaceholderBillboard = stage.get_actor(count + 1)
	for slot: int in count + 1:
		var other: PlaceholderBillboard = stage.get_actor(slot)
		if slot == 0 or other == null:
			continue
		assert_gt(Vector2(other.global_position.x - second.global_position.x, other.global_position.z - second.global_position.z).length(),
				second.block_size.x, "the next spawn stands on nobody")
	for i: int in count:
		assert_eq(guard.get_actors()[i].global_position, standing[i], "nobody already standing moves")
	stage.free_spawned()


## Every living enemy's aim point and badge anchors are inside the play area (the settings' frame_rect, slightly
## grown for the badge heads) and the visible rect.
func _assert_all_on_screen(world: RoomWorld, stage: WorldCombatStage, slots: Array[int], label: String) -> void:
	var size: Vector2 = world.get_camera().get_viewport().get_visible_rect().size
	var rect: Rect2 = world.get_camera().get_settings().frame_rect.grow(0.02)
	for slot: int in slots:
		for at: Vector2 in [stage.get_screen_point(slot), stage.get_screen_anchor(slot), stage.get_feet_anchor(slot)]:
			assert_true(at.is_finite(), "%s: slot %d is in front of the camera" % [label, slot])
			assert_true(rect.has_point(at / size), "%s: slot %d at %s is inside the play area" % [label, slot, at / size])


## Spawns far to the side until the group no longer fits the opening shot, re-frames like the combat scene (HOME on
## the spawn), checks everyone is on screen and nobody moved, then kills the spawns and checks the camera comes in.
func _spawn_and_die(world: RoomWorld, guard: WorldEnemy, label: String) -> void:
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	stage.spawn_places.clear()
	stage.spawn_row_step = 2.5
	var start: float = world._fight_rig.get_home().distance
	var standing: Array[Vector3] = []
	var slots: Array[int] = []
	for i: int in guard.get_actors().size():
		standing.append(guard.get_actors()[i].global_position)
		slots.append(i)
	var first_spawn: int = slots.size()
	for i: int in 3:
		stage.add_enemy_actor(first_spawn + i, 0, null)
		slots.append(first_spawn + i)
		assert_true(stage.is_frame_dirty())
		stage.play_shot(CombatStage.Shot.HOME, CombatStage.WITCH, 1.0, 0.0)
		assert_false(stage.is_frame_dirty())
	assert_true(world.is_camera_at_home(), label)
	assert_gt(world._fight_rig.get_home().distance, start, "%s: the camera pulled back" % label)
	_assert_all_on_screen(world, stage, slots, label)
	for i: int in standing.size():
		assert_eq(guard.get_actors()[i].global_position, standing[i], "%s: nobody already standing moves" % label)
	var pulled: float = world._fight_rig.get_home().distance
	for i: int in 3:
		stage.play_death(first_spawn + i, 0.0)
		stage.play_shot(CombatStage.Shot.HOME, CombatStage.WITCH, 1.0, 0.0)
		slots.erase(first_spawn + i)
	assert_lt(world._fight_rig.get_home().distance, pulled, "%s: the camera came back in" % label)
	_assert_all_on_screen(world, stage, slots, label + " after the deaths")
	stage.free_spawned()


func test_spawns_far_away_pull_the_depth_camera_back_and_deaths_bring_it_in() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	_spawn_and_die(world, guard, "depth")


func test_the_flat_row_reframes_for_spawns_too() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var layout := FightLayoutSettings.new()
	layout.depth_enabled = false
	world.fight_layout = layout
	var guard: WorldEnemy = _enemy_with(world, FightFormation.Variant.ROW)
	await world.frame_fight(guard, 0.0)
	_spawn_and_die(world, guard, "flat row")
	assert_true(world.get_camera().lens_is_follow(), "the flat row keeps the follow lens")


func test_the_last_death_does_not_reframe() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var guard: WorldEnemy = _depth_enemy(world)
	await world.frame_fight(guard, 0.0)
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	var count: int = guard.get_actors().size()
	for i: int in count - 1:
		stage.play_death(i, 0.0)
		assert_true(stage.is_frame_dirty(), "a death with enemies left re-frames")
		stage.play_shot(CombatStage.Shot.HOME, CombatStage.WITCH, 1.0, 0.0)
	stage.play_death(count - 1, 0.0)
	assert_false(stage.is_frame_dirty(), "the fight is over: the victory ease, not a re-frame")


#region Fades and backdrop (SDD 9, D7)
## A room built in code: a wide ground patch, the spawn, two optional enemy groups far apart (the fight one and a
## bystander), taken from an optional enemy of the final room.
func _fade_room() -> PackedScene:
	var encounter: EncounterData = MINIBOSS_RECIPE.ramp.entries[0].encounter
	var root := RoomLayout.new()
	root.name = "FadeRoom"
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	root.add_child(spawn)
	var ground := GroundPatch.new()
	ground.size = Vector2(60, 60)
	root.add_child(ground)
	var places: Array[Vector3] = [Vector3(-6, 0, 2), Vector3(14, 0, -10)]
	for i: int in 2:
		var enemy := WorldEnemy.new()
		enemy.name = "Group%d" % i
		enemy.role = RoomRules.Role.OPTIONAL
		enemy.encounter = encounter
		enemy.position = places[i]
		root.add_child(enemy)
	for child: Node in root.get_children():
		child.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func _fade_world() -> RoomWorld:
	var world: RoomWorld = _world(_fade_room(), _node(MapNodeData.Kind.MINIBOSS, "fades"), _next(0))
	return world


func _group(world: RoomWorld, name: String) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.name == name:
			return enemy
	return null


func _sprite_alphas(enemy: WorldEnemy) -> Array[float]:
	var alphas: Array[float] = []
	for actor: PlaceholderBillboard in enemy.get_actors():
		for sprite: Node in actor.find_children("*", "Sprite3D", true, false):
			alphas.append((sprite as Sprite3D).modulate.a)
	return alphas


## A tall wall just short of the first enemy, across the line from the home camera.
func _add_blocking_wall(world: RoomWorld, fight: WorldEnemy) -> WallBlock:
	var home: FightCameraPose = world._fight_rig.get_home()
	var target: Vector3 = fight.get_actors()[0].global_position
	var wall := WallBlock.new()
	wall.size = Vector3(4.0, 4.0, 0.4)
	# A drawn stone wall: its shader material fades through its plain stand-in.
	wall.stone = true
	world.get_layout().add_child(wall)
	var at: Vector3 = home.position.lerp(target, 0.85)
	wall.global_position = Vector3(at.x, 0.0, at.z)
	var dir: Vector3 = target - home.position
	wall.rotation.y = atan2(dir.x, dir.z)
	world.refresh_fade_cache()
	return wall


func test_a_bystander_group_fades_for_the_fight_and_everything_returns() -> void:
	var world: RoomWorld = _fade_world()
	var fight: WorldEnemy = _group(world, "Group0")
	var other: WorldEnemy = _group(world, "Group1")
	var before: Array[float] = _sprite_alphas(other)
	await world.frame_fight(fight, 0.0)
	assert_true(world.get_fight_plan().is_depth())
	assert_true(world.is_faded(other), "the group that is not in the fight fades")
	assert_false(world.is_faded(fight), "the fight's own group never does")
	for a: float in _sprite_alphas(other):
		assert_lt(a, 1.0)
	assert_true(world.is_backdrop_shown(), "the mist is up in a depth fight")
	world.finish_fight(fight, true)
	assert_true(world.is_faded(other), "the fight look stays through the banner")
	await world.release_camera(0.0)
	assert_false(world.is_faded(other))
	assert_eq(_sprite_alphas(other), before, "exactly as before")
	assert_false(world.is_backdrop_shown())


func test_a_blocking_prop_fades_and_one_out_of_the_way_does_not() -> void:
	var world: RoomWorld = _fade_world()
	var fight: WorldEnemy = _group(world, "Group0")
	await world.frame_fight(fight, 0.0)
	var wall: WallBlock = _add_blocking_wall(world, fight)
	assert_false(world.is_faded(wall))
	var aside := WallBlock.new()
	aside.size = Vector3(4.0, 4.0, 0.4)
	world.get_layout().add_child(aside)
	aside.global_position = Vector3(-25, 0, 20)
	world.refresh_fade_cache()
	# The refresh a spawn re-frame runs: the actors and the home shot stay, the props are tested again.
	world._refresh_fades(world.make_combat_stage(fight) as WorldCombatStage)
	assert_true(world.is_faded(wall), "the wall between the camera and an enemy fades")
	assert_false(world.is_faded(aside), "a wall that hides nobody stays solid")
	wall.global_position += Vector3(40, 0, 0)
	world.refresh_fade_cache()
	world._refresh_fades(world._combat_stage)
	await wait_seconds(world.fight_layout.fade_in_seconds + 0.15)
	assert_false(world.is_faded(wall), "a prop that no longer blocks is un-faded by the next refresh")
	world.end_fight_staging(true)
	assert_false(world.is_faded(wall), "an abandoned fight brings it back at once")


func test_framing_a_fight_twice_leaves_no_stale_fade() -> void:
	var world: RoomWorld = _fade_world()
	var fight: WorldEnemy = _group(world, "Group0")
	var other: WorldEnemy = _group(world, "Group1")
	await world.frame_fight(fight, 0.0)
	await world.frame_fight(other, 0.0)
	assert_true(world.is_faded(fight), "the first group is a bystander of the second fight")
	assert_false(world.is_faded(other))
	world.end_fight_staging(true)
	assert_false(world.is_faded(fight))
	assert_false(world.is_faded(other))


func test_the_flat_row_keeps_its_walls_solid() -> void:
	var world: RoomWorld = _fade_world()
	var layout := FightLayoutSettings.new()
	layout.depth_enabled = false
	world.fight_layout = layout
	var fight: WorldEnemy = _group(world, "Group0")
	var other: WorldEnemy = _group(world, "Group1")
	var decor: Array[Node3D] = _add_decor(world)
	var wall := WallBlock.new()
	wall.size = Vector3(4.0, 4.0, 0.4)
	world.get_layout().add_child(wall)
	wall.global_position = fight.global_position + Vector3(0, 0, 1.0)
	world.refresh_fade_cache()
	await world.frame_fight(fight, 0.0)
	assert_eq(world.get_fight_variant(), FightFormation.Variant.ROW)
	assert_true(world.is_faded(other), "bystanders fade in the flat row")
	assert_false(_is_drawn(decor[0]), "and so do the decorations")
	assert_false(world.is_faded(wall), "walls do not: the camera is the one of exploring")
	assert_false(world.is_backdrop_shown(), "and there is no mist")
	world.end_fight_staging(true)
	assert_true(_is_drawn(decor[0]))


## A lantern with its glow and light, a gathering spot and one that is used up, far from the fight.
func _add_decor(world: RoomWorld) -> Array[Node3D]:
	var lantern := PlaceholderBillboard.new()
	lantern.add_to_group(FightFader.DECOR_GROUP)
	var glow := GlowSprite.new()
	glow.look = load("res://data/dungeon/scenery/glows/lantern.tres") as GlowLook
	lantern.add_child(glow)
	lantern.add_child(OmniLight3D.new())
	var things: Array[Node3D] = [lantern, _spot_with(1), _spot_with(1)]
	for i: int in things.size():
		things[i].position = Vector3(-20 + i * 2, 0, 18)
		world.get_layout().add_child(things[i])
	(things[2] as GatheringSpot).set_presses_left(0)
	world.refresh_fade_cache()
	return things


func _spot_with(units: int) -> GatheringSpot:
	var gives := IngredientAmount.new()
	gives.ingredient = IngredientData.new()
	gives.ingredient.id = &"ghostwheat"
	gives.amount = units
	var spot := GatheringSpot.new()
	spot.yields = [gives]
	return spot


## Whether the camera draws anything of [param thing] (its glow and light included).
func _is_drawn(thing: Node3D) -> bool:
	for node: Node in thing.find_children("*", "VisualInstance3D", true, false):
		var drawn := node as VisualInstance3D
		if drawn is Light3D:
			if (drawn as Light3D).light_energy > 0.0:
				return true
		elif drawn.is_visible_in_tree() and drawn.layers != 0:
			return true
	return false


func test_decorations_are_gone_in_a_fight_and_back_after_every_end() -> void:
	var world: RoomWorld = _fade_world()
	var fight: WorldEnemy = _group(world, "Group0")
	var decor: Array[Node3D] = _add_decor(world)
	var lantern: Node3D = decor[0]
	await world.frame_fight(fight, 0.0)
	assert_true(world.get_fight_plan().is_depth())
	assert_false(_is_drawn(lantern), "with its glow and light")
	assert_false(_is_drawn(decor[1]), "a gathering spot too")
	assert_false(_is_drawn(_group(world, "Group1")), "and the enemies that are not in the fight")
	assert_true(_is_drawn(fight))
	# A spawn or a death re-frames.
	var stage := world.make_combat_stage(fight) as WorldCombatStage
	world._refresh_fades(stage)
	stage.play_death(0, 0.0)
	stage.play_shot(CombatStage.Shot.HOME, CombatStage.WITCH, 1.0, 0.0)
	await wait_seconds(world.fight_layout.fade_in_seconds + 0.15)
	assert_false(_is_drawn(lantern), "a re-frame brings nothing back")
	world.end_fight_staging(true)
	assert_true(_is_drawn(lantern), "an abandoned fight brings it back at once")
	assert_true(_is_drawn(decor[1]))
	assert_false(_is_drawn(decor[2]), "a used-up spot stays away")
	await world.frame_fight(fight, 0.0)
	world.finish_fight(fight, true)
	assert_false(_is_drawn(lantern), "gone through the banner")
	await world.release_camera(0.1)
	await wait_seconds(world.fight_layout.fade_in_seconds + 0.15)
	assert_true(_is_drawn(lantern))
	assert_false(world.is_faded(lantern), "nothing of the fade is left")
	assert_false(_is_drawn(decor[2]))
	await world.frame_fight(_group(world, "Group1"), 0.0)
	world.load_room(_fade_room(), _node(MapNodeData.Kind.MINIBOSS, "fades"), _next(0), SETTINGS)
	assert_eq(world._fader.faded_units().size(), 0, "a new room starts with nothing faded")


## Every decoration of the real rooms carries the group: hand-placed ones, stitched ones, spots and the feature.
func test_every_billboard_of_a_real_room_leaves_for_a_fight() -> void:
	var worlds: Array[RoomWorld] = [_world_for(_node(MapNodeData.Kind.CAMPFIRE, "here"), _next(2))]
	for path: String in ["abyss_edge_room", "prologue_room"]:
		worlds.append(_world(load("res://data/dungeon/unique_rooms/%s.tscn" % path) as PackedScene, _node(MapNodeData.Kind.MINIBOSS, "here"), _next(1)))
	for world: RoomWorld in worlds:
		var fight: WorldEnemy = world.get_enemies()[0]
		await world.frame_fight(fight, 0.0)
		var checked: int = 0
		for found: Node in world.get_layout().find_children("*", "Node3D", true, false):
			if found is PlaceholderBillboard and not fight.is_ancestor_of(found):
				checked += 1
				assert_false(_is_drawn(found as Node3D), "%s in %s" % [found.get_path(), world.get_layout().name])
		assert_gt(checked, 0)
		world.end_fight_staging(true)


## The forest has tall grass, but a room may switch it off (the prologue does).
func test_a_room_can_switch_the_tall_grass_off() -> void:
	for wanted: bool in [true, false]:
		var world: RoomWorld = _world(load("res://data/dungeon/unique_rooms/abyss_edge_room.tscn") as PackedScene,
				_node(MapNodeData.Kind.MINIBOSS, "here"), _next(1))
		var layout: Node = (load("res://data/dungeon/unique_rooms/abyss_edge_room.tscn") as PackedScene).instantiate()
		(layout as RoomLayout).tall_grass = wanted
		world.load_layout(layout, _node(MapNodeData.Kind.MINIBOSS, "grass"), [], null)
		assert_eq(world.get_biome().tall_grass != null, true, "the edge is the forest")
		assert_eq(world.get_tall_grass().is_empty(), not wanted, "tall_grass = %s" % wanted)
	var prologue: RoomLayout = autofree((load("res://data/dungeon/unique_rooms/prologue_room.tscn") as PackedScene).instantiate())
	assert_false(prologue.tall_grass, "none in the prologue")


## The fade room with a wall block big enough for a giant pillar at [param at]; a second call replaces the room.
func _load_pillar_room(world: RoomWorld, at: Vector3) -> void:
	var layout: Node = _fade_room().instantiate()
	var block := WallBlock.new()
	block.size = Vector3(1.5, 0.7, 1.5)
	block.position = at
	layout.add_child(block)
	world.load_layout(layout, _node(MapNodeData.Kind.MINIBOSS, "pillar"), [], null)


func test_a_giant_pillar_turns_see_through_for_the_witch_in_any_state_and_always_returns() -> void:
	var world: RoomWorld = _fade_world()
	_load_pillar_room(world, Vector3(20, 0, 15))
	assert_eq(world.get_inner_walls().get_columns().size(), 1)
	var column: MeshInstance3D = world.get_inner_walls().get_columns()[0]
	var block := world.get_layout().find_all(WallBlock).back() as WallBlock
	var shape: CylinderShape3D = (block.get_children(true).filter(func(n: Node) -> bool: return n is CollisionShape3D)[0] \
			as CollisionShape3D).shape as CylinderShape3D
	assert_not_null(shape, "a column stops the witch with a round shape")
	assert_almost_eq(shape.radius, block.size.x * 0.5, 0.001, "inside its square")
	var solid: Material = column.material_override
	var sight: SeeThroughSettings = world.inner_walls.see_through
	var back: float = sight.hold_seconds + sight.check_seconds * 2.0 + sight.fade_in_seconds + 0.3
	world.teleport_witch(Vector3(20, 0, 12.5))
	world.get_camera().snap()
	await wait_seconds(sight.check_seconds + 0.2)
	assert_true(world.is_faded(column), "she stands behind it")
	world.teleport_witch(Vector3(-20, 0, 20))
	world.get_camera().snap()
	await wait_seconds(back)
	assert_false(world.is_faded(column), "nothing is behind it any more")
	assert_eq(column.material_override, solid, "exactly as before")
	# A fight broken off, and a room left, while it is see-through.
	world._pillar_sight.watch_fight([Vector3(20, 6, 21)], [FightOcclusion.ActorBox.make(Vector3(20, 0, 12), 1.0, 0.4)])
	await wait_seconds(sight.check_seconds + 0.2)
	assert_true(world.is_faded(column), "it hides someone in the fight")
	world.end_fight_staging(true)
	await wait_seconds(back)
	assert_false(world.is_faded(column), "an abandoned fight leaves nothing behind")
	world.teleport_witch(Vector3(20, 0, 12.5))
	world.get_camera().snap()
	await wait_seconds(sight.check_seconds + 0.2)
	_load_pillar_room(world, Vector3(-20, 0, 15))
	assert_eq(world.get_inner_walls().get_columns().size(), 1)
	assert_false(world.is_faded(world.get_inner_walls().get_columns()[0]), "a new room starts solid")


func test_fades_can_be_turned_off() -> void:
	var world: RoomWorld = _fade_world()
	var layout := FightLayoutSettings.new()
	layout.fades_enabled = false
	world.fight_layout = layout
	var fight: WorldEnemy = _group(world, "Group0")
	await world.frame_fight(fight, 0.0)
	assert_false(world.is_faded(_group(world, "Group1")))
	world.end_fight_staging(true)


func test_the_victory_pose_is_held_until_the_camera_is_released() -> void:
	var world: RoomWorld = _fade_world()
	var fight: WorldEnemy = _group(world, "Group0")
	await world.frame_fight(fight, 0.0)
	var stage := world.make_combat_stage(fight) as WorldCombatStage
	var home: Vector3 = world.get_camera().global_position
	stage.play_shot(CombatStage.Shot.VICTORY, CombatStage.WITCH, 0.16, 0.0)
	assert_true(stage.is_victory_held())
	var moved: Vector3 = world.get_camera().global_position
	assert_false(world.is_camera_at_home(), "the camera left the home shot")
	assert_lt(moved.distance_to(home), 20.0)
	stage.clear_shots()
	assert_almost_eq(world.get_camera().global_position, moved, Vector3.ONE * 0.001, "a settle does not snap it home")
	stage.play_shot(CombatStage.Shot.HOME, CombatStage.WITCH, 1.0, 0.0)
	assert_almost_eq(world.get_camera().global_position, moved, Vector3.ONE * 0.001, "and no home ease follows")
	world.finish_fight(fight, true)
	assert_almost_eq(world.get_camera().global_position, moved, Vector3.ONE * 0.001, "nor does finishing the fight")
	stage.clear_shots()  # the freed combat scene still holds its stage and settles it on exit
	assert_almost_eq(world.get_camera().global_position, moved, Vector3.ONE * 0.001, "nor does the scene's exit")
	await world.release_camera(0.0)
	assert_true(world.get_camera().is_following())


func test_depth_badges_keep_raw_anchors_in_the_flat_row() -> void:
	var world: RoomWorld = _fade_world()
	var layout := FightLayoutSettings.new()
	layout.depth_enabled = false
	world.fight_layout = layout
	var fight: WorldEnemy = _group(world, "Group0")
	await world.frame_fight(fight, 0.0)
	var stage := world.make_combat_stage(fight) as WorldCombatStage
	var sizes: Dictionary[int, Vector2] = {CombatStage.WITCH: Vector2(200, 80), 0: Vector2(200, 80), 1: Vector2(200, 80),
			CombatStage.feet_key(0): Vector2(150, 80)}
	var anchors: Dictionary[int, Vector2] = stage.resolve_badge_anchors(sizes, 0.1, true)
	for slot: int in sizes:
		if slot >= CombatStage.FEET_KEY:
			assert_eq(anchors[slot], stage.get_feet_anchor(slot - CombatStage.FEET_KEY), "the feet column is not slid")
		else:
			assert_eq(anchors[slot], stage.get_screen_anchor(slot), "slot %d is not slid" % slot)
	world.end_fight_staging(true)
#endregion


func test_the_final_room_has_a_shop_and_a_well_besides_the_boss() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var final: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.is_final:
			final = node
	assert_not_null(final, "the map has a final node")
	assert_eq(final.kind, MapNodeData.Kind.SHOP, "the last stop before the boss sells cards")
	final.level = maxi(final.level, 3)
	var built: RoomBuilder.Built = RoomBuilder.build(final, 0, 5)
	assert_not_null(built, "the final room builds")
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.load_layout(built.layout, final, [] as Array[MapNodeData], SETTINGS)  # as the game loads a stitched room
	assert_not_null(world.get_centrepiece(), "the final room has its feature")
	assert_eq(world.get_centrepiece().kind, MapNodeData.Kind.SHOP, "and it is a shop")
	assert_not_null(world.get_well(), "the final room has a well")
	assert_not_null(world.get_pentagram(), "and the pentagram")
	assert_not_null(_first(world, RoomRules.Role.BOSS), "and the boss")


## A world in the final room, its boss hall included.
func _final_world() -> RoomWorld:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var final: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.is_final:
			final = node
	final.level = maxi(final.level, 3)
	var built: RoomBuilder.Built = RoomBuilder.build(final, 0, 5)
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.load_layout(built.layout, final, [] as Array[MapNodeData], SETTINGS)
	return world


## Rule: the boss room is dark round the boss from his summon on, the light returns when he is beaten, and a resumed room
## with him beaten is light at once.
func test_the_dark_round_the_boss_lifts_when_he_is_beaten() -> void:
	var world: RoomWorld = _final_world()
	assert_eq(world.get_boss_gloom().get_darkness(), 0.0, "light before he is summoned")
	_skip_grace(world)
	var boss: WorldEnemy = world.begin_summon()
	await world.play_summon(boss, true)
	assert_eq(world.get_boss_gloom().get_darkness(), 1.0, "dark while the boss stands")
	world.finish_fight(boss, false)
	assert_eq(world.get_boss_gloom().get_darkness(), 1.0, "a lost fight leaves it dark")
	_skip_grace(world)
	assert_true(world.trigger_encounter(boss))
	world.finish_fight(boss, true)
	world.release_camera(0.0)
	await wait_for_signal(get_tree().create_timer(4.0).timeout, 5.0)
	assert_eq(world.get_boss_gloom().get_darkness(), 0.0, "light once he is beaten")
	var resumed: RoomWorld = _final_world()
	resumed.restore_state(world.snapshot_state())
	assert_eq(resumed.get_boss_gloom().get_darkness(), 0.0, "a resumed room is light at once")


const EDGE_ROOM: PackedScene = preload("res://data/dungeon/unique_rooms/abyss_edge_room.tscn")


## Rule: the abyss edge has two exit doors behind one fight: both stay shut while its guard lives and open when it falls.
func test_the_edge_room_has_two_doors_behind_one_guard() -> void:
	var world: RoomWorld = _world(EDGE_ROOM, _node(MapNodeData.Kind.START, "edge"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
	assert_not_null(guard)
	assert_eq(guard.blocked_slots().size(), 2, "one guard blocks both doors")
	for slot: int in 2:
		assert_false(world.get_door(slot).is_open(), "door %d is closed while the guard lives" % slot)
	_skip_grace(world)
	assert_true(world.trigger_encounter(guard))
	world.finish_fight(guard, true)
	for slot: int in 2:
		assert_true(world.get_door(slot).is_open(), "door %d opens when the guard falls" % slot)


## A forest room with an ingredient in its grass: the first run seed that hides one there.
func _world_with_hidden(from_seed: int = 1) -> RoomWorld:
	for seed_value: int in range(from_seed, from_seed + 60):
		var world: RoomWorld = _forest_world(seed_value)
		if world.get_hidden_ingredient() != null:
			return world
		world.free()
	fail_test("no seed hides an ingredient")
	return null


func _forest_world(run_seed: int) -> RoomWorld:
	var node: MapNodeData = _node(MapNodeData.Kind.MINIBOSS, "here")
	node.recipe = MINIBOSS_RECIPE
	node.level = 2
	var built: RoomBuilder.Built = RoomBuilder.build(node, 2, 5)
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.gather_seed = run_seed
	world.load_layout(built.layout, node, _next(2), SETTINGS)
	return world


func test_walking_onto_the_hidden_ingredient_picks_it_up_once() -> void:
	var world: RoomWorld = _world_with_hidden()
	var hidden: HiddenIngredient = world.get_hidden_ingredient()
	var at := Vector2(hidden.global_position.x, hidden.global_position.z)
	assert_true(world.get_tall_grass().any(func(patch: TallGrassPlan.Patch) -> bool: return patch.contains(at)), "in the grass")
	for enemy: WorldEnemy in world.get_enemies():
		world.get_rules().defeat(enemy.get_enemy_id())
	watch_signals(world)
	world.set_exploring(true)
	world._step(0.0)
	assert_signal_emit_count(world, "gathered", 0, "not from the entrance")
	assert_false(world.snapshot_state().has("hidden_taken"))
	world.teleport_witch(hidden.global_position)
	world._step(0.0)
	assert_signal_emit_count(world, "gathered", 1, "by itself, nothing to press")
	assert_eq(get_signal_parameters(world, "gathered")[0], {hidden.ingredient.id: 1} as Dictionary[StringName, int])
	world._step(0.0)
	assert_signal_emit_count(world, "gathered", 1, "only once")


func test_a_taken_hidden_ingredient_stays_gone_on_resume() -> void:
	var world: RoomWorld = _world_with_hidden()
	var seed_value: int = world.gather_seed
	var before: Dictionary = world.snapshot_state()
	var at: Vector3 = world.get_hidden_ingredient().global_position
	assert_eq(world.take_hidden_ingredient().size(), 1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.snapshot_state()))
	var again: RoomWorld = _forest_world(seed_value)
	assert_eq(again.get_hidden_ingredient().global_position, at, "the same place for the same run")
	again.restore_state(before)
	assert_false(again.get_hidden_ingredient().taken, "still there when it was not found")
	again.restore_state(saved)
	assert_true(again.take_hidden_ingredient().is_empty(), "taken stays taken")


func test_the_animated_hidden_ingredient_waits_for_its_rustle_or_a_flush() -> void:
	var world: RoomWorld = _world_with_hidden()
	world.animate_gathering = true
	watch_signals(world)
	assert_eq(world.take_hidden_ingredient().size(), 1)
	assert_signal_emit_count(world, "gathered", 0)
	world.flush_gathering()
	assert_signal_emit_count(world, "gathered", 1)


func _yields(world: RoomWorld) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	for spot: GatheringSpot in world.get_gathering_spots():
		var bundle: Dictionary = {}
		for part: IngredientAmount in spot.yields:
			bundle[part.ingredient.id] = part.amount
		found[String(world.get_layout().get_path_to(spot))] = bundle
	return found


func test_spots_roll_their_yield_from_the_gather_seed() -> void:
	var first: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var yields: Dictionary[String, Dictionary] = _yields(first)
	assert_false(yields.is_empty(), "the room has spots")
	for path: String in yields:
		assert_false(yields[path].is_empty(), "%s gives something" % path)
	var again: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	assert_eq(_yields(again), yields, "the same room and seed give the same (a resumed room)")


func test_only_the_last_press_of_a_spot_makes_it_gone() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	world.animate_gathering = true
	var again: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	watch_signals(world)
	var units: int = 0
	for index: int in world.get_gathering_spots().size():
		var spot: GatheringSpot = world.get_gathering_spots()[index]
		var uses: int = spot.uses
		units += uses
		assert_eq(spot.get_presses_left(), uses, "%s takes its uses" % spot.name)
		for i: int in uses - 1:
			world.harvest(spot)
			assert_false(spot.is_gone(), "press %d of %d leaves it standing" % [i + 1, uses])
			assert_true(spot.visible)
		again.restore_state(world.snapshot_state())
		var resumed: GatheringSpot = again.get_gathering_spots()[index]
		assert_eq(resumed.get_presses_left(), 1, "a half-gathered spot resumes where it was")
		assert_true(resumed.visible)
		world.harvest(spot)
		assert_true(spot.is_gone(), "the last press empties it")
	world.flush_gathering()
	assert_signal_emit_count(world, "gathered", units, "one grant for every ingredient of the room")


## Every biome gets its own look and gates, and loading rooms in a row changes nothing for good: one vignette, and the
## light levels of a room depend on that room only.
func test_each_room_takes_its_biome_and_leaves_nothing_behind() -> void:
	var world: RoomWorld = ROOM_WORLD.instantiate()
	var top := world.biomes[0].duplicate() as DungeonBiome
	var deep := world.biomes[0].duplicate() as DungeonBiome
	top.from_level = 1
	deep.from_level = 5
	deep.look = AbyssLook.new()
	deep.look.void_color = Color(0.8, 0.8, 0.7)
	deep.look.vignette_strength = 0.0
	deep.look.moon_energy = top.look.moon_energy + 0.5
	deep.gates = top.gates.duplicate() as GateSet
	world.biomes = [top, deep]
	add_child_autofree(world)
	var sun := world.get_node(^"Sun") as DirectionalLight3D
	var env: Environment = (world.get_node(^"Environment") as WorldEnvironment).environment
	for level: int in [1, 5, 1, 1, 5]:
		var node: MapNodeData = _node(MapNodeData.Kind.MINIBOSS, "biome_room")
		node.recipe = MINIBOSS_RECIPE
		node.level = level
		var built: RoomBuilder.Built = RoomBuilder.build(node, 1, 5)
		var scale: float = 0.5
		(built.layout as RoomLayout).light_scale = scale
		world.load_layout(built.layout, node, _next(1), SETTINGS)
		var biome: DungeonBiome = deep if level == 5 else top
		assert_eq(world.get_biome(), biome)
		assert_eq(world.get_scenery_context().biome, biome)
		assert_eq(world.get_door(0).gate_set, biome.gates)
		assert_eq(env.background_color, biome.look.void_color)
		assert_almost_eq(sun.light_energy, biome.look.moon_energy * scale, 0.0001)
		assert_almost_eq(env.ambient_light_energy, biome.look.ambient_energy * scale, 0.0001)
		var vignettes: Array[Node] = world.find_children("Vignette*", "CanvasLayer", true, false)
		assert_eq(vignettes.size(), 1, "one vignette")
		assert_eq((vignettes[0] as CanvasLayer).visible, biome.look.vignette_strength > 0.0)
		# The replaced room is freed at the end of the frame.
		await wait_process_frames(1)


## Two faders may want one spot: the fight's and the one that uncovers the witch. Neither may take the other's half-way
## fade for the spot as drawn, or it stays a ghost.
func test_a_spot_that_covers_the_witch_is_never_left_half_faded_by_a_fight() -> void:
	var world: RoomWorld = _world_for(_node(MapNodeData.Kind.MINIBOSS, "here"), _next(2))
	var spot: GatheringSpot = world.get_gathering_spots()[0]
	var sight := PillarSight.new(world)
	var fight := FightFader.new(world)
	var settings := SeeThroughSettings.new()
	var spots: Array[GatheringSpot] = [spot]
	sight.watch(autofree(InnerWalls.new()) as InnerWalls, settings, spots, fight.is_faded)
	var feet: Vector3 = spot.global_position + Vector3(0.0, 0.0, -0.3)
	var witch := FightOcclusion.ActorBox.new()
	witch.feet = feet
	var targets: Callable = func() -> Array[FightOcclusion.ActorBox]: return [witch] as Array[FightOcclusion.ActorBox]
	fight.fade_to(spot, 0.0, 0.0)
	fight.fade_to(spot, 1.0, 5.0)
	sight.tick(1.0, Transform3D(), targets)
	assert_false(sight.is_faded(spot), "left alone while the fight brings it back")
	fight.restore_all(0.0)
	sight.tick(1.0, Transform3D(), targets)
	assert_true(sight.is_faded(spot), "it covers her")
	witch.feet = feet + Vector3(0.0, 0.0, 5.0)
	sight.tick(1.0, Transform3D(), targets)
	assert_true(sight.is_faded(spot), "on its way back")
	sight.end_fight()
	assert_false(sight.is_faded(spot), "a fight finds it as drawn")
