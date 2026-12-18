extends GutTest
## The explorable room world (Explorable Abyss SDD 6-11) driven through its test API:
## every catalog room loads, touching an enemy starts its fight only outside grace,
## a won fight opens its door, gathering spots deplete, the pentagram opens after
## the boss. Expectations come from the room data, never from fixed numbers.

const ROOM_WORLD := preload("res://features/dungeon/world/room_world.tscn")
const CATALOG: DungeonRoomCatalog = preload("res://data/dungeon/room_catalog.tres")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")
const BOOK: RecipeBook = preload("res://data/recipe_book.tres")


func _node(kind: MapNodeData.Kind, id: String, is_final: bool = false) -> MapNodeData:
	var n := MapNodeData.new()
	n.id = StringName(id)
	n.kind = kind
	n.is_final = is_final
	return n


func _next(count: int) -> Array[MapNodeData]:
	var next: Array[MapNodeData] = []
	var kinds: Array[MapNodeData.Kind] = [MapNodeData.Kind.COMBAT, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR]
	for i: int in count:
		next.append(_node(kinds[i % kinds.size()], "next_%d" % i))
	return next


func _world(layout: PackedScene, node: MapNodeData, next: Array[MapNodeData]) -> RoomWorld:
	var world: RoomWorld = ROOM_WORLD.instantiate()
	add_child_autofree(world)
	world.load_room(layout, node, next, SETTINGS)
	return world


func _skip_grace(world: RoomWorld) -> void:
	world.get_rules().tick(SETTINGS.grace_seconds + 0.1)


func _first(world: RoomWorld, role: RoomRules.Role) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == role:
			return enemy
	return null


func test_every_catalog_room_loads() -> void:
	var cases: Array[MapNodeData] = [
		_node(MapNodeData.Kind.COMBAT, "combat"), _node(MapNodeData.Kind.COMBAT, "final", true),
		_node(MapNodeData.Kind.CAMPFIRE, "campfire"), _node(MapNodeData.Kind.CAULDRON, "cauldron"),
		_node(MapNodeData.Kind.ALTAR, "altar"),
	]
	for node: MapNodeData in cases:
		var layout: PackedScene = CATALOG.scene_for(node)
		assert_not_null(layout, "%s has a room" % node.id)
		var next: Array[MapNodeData] = _next(0 if node.is_final else 2)
		var world: RoomWorld = _world(layout, node, next)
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
			assert_false(world.get_pentagram().is_active(), "pentagram guarded at first")
		elif node.is_perk():
			assert_not_null(world.get_centrepiece(), "%s has a centrepiece" % node.id)
			assert_eq(world.get_centrepiece().kind, node.kind, "centrepiece matches the perk")
			assert_eq(world.get_enemies().size(), 0, "perk rooms have no enemies")
			assert_false(world.get_gathering_spots().is_empty(), "perk rooms have a gathering spot")
			for door: ExitDoor in world.get_doors():
				assert_true(door.is_open(), "unguarded door is open")
		else:
			var guarded: int = 0
			for door: ExitDoor in world.get_doors():
				assert_false(door.is_open(), "door %d closed while its guard lives" % door.slot)
				guarded += 1
			assert_eq(guarded, 2, "combat room has two exit doors")
			assert_gt(world.get_gathering_spots().size(), 0, "combat room has gathering spots")
		world.queue_free()
		await wait_process_frames(1)


func test_touch_starts_fight_only_outside_grace_and_a_win_opens_the_door() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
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
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	world.set_exploring(true)
	_skip_grace(world)
	watch_signals(world)
	var optional: WorldEnemy = _first(world, RoomRules.Role.OPTIONAL)
	world.teleport_witch(optional.global_position)
	await wait_physics_frames(3)
	assert_signal_emitted_with_parameters(world, "encounter_triggered", [optional])
	assert_signal_emit_count(world, "encounter_triggered", 1, "one fight only")


func test_keyboard_moves_the_witch_and_obi_follows() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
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


func test_doors_beyond_the_next_nodes_are_unused_and_lose_their_guard() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(1))
	for door: ExitDoor in world.get_doors():
		assert_eq(door.is_used(), door.slot < 1, "door %d used" % door.slot)
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == RoomRules.Role.GUARD:
			assert_lt(enemy.door_slot, 1, "no guard for an unused door")
	var unused: ExitDoor = world.get_door(1)
	assert_false(world.enter_door(unused.slot))


func test_map_node_overrides_replace_default_encounters() -> void:
	var guard_fight := EncounterData.new()
	guard_fight.enemies.assign([EnemyData.new(), EnemyData.new()])
	var optional_fight := EncounterData.new()
	optional_fight.enemies.assign([EnemyData.new()])
	var node := _node(MapNodeData.Kind.COMBAT, "here")
	node.guard_encounters.assign([null, guard_fight])
	node.optional_encounters.assign([optional_fight])
	var world: RoomWorld = _world(CATALOG.combat_room, node, _next(2))
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == RoomRules.Role.GUARD and enemy.door_slot == 1:
			assert_eq(enemy.encounter, guard_fight)
			assert_eq(enemy.get_actors().size(), 2)
		elif enemy.role == RoomRules.Role.GUARD:
			assert_ne(enemy.encounter, guard_fight, "null entry keeps the default")
		elif enemy.optional_slot == 0:
			assert_eq(enemy.encounter, optional_fight)


func test_harvesting_depletes_a_spot() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	watch_signals(world)
	var spot: GatheringSpot = world.get_gathering_spots()[0]
	var presses: int = spot.presses
	for i: int in presses:
		assert_false(spot.is_depleted())
		assert_false(world.harvest(spot).is_empty(), "press %d gives ingredients" % i)
	assert_true(spot.is_depleted())
	assert_true(world.harvest(spot).is_empty(), "nothing once depleted")
	assert_signal_emit_count(world, "gathered", presses)


func test_entry_room_gathering_crafts_at_least_one_recipe() -> void:
	# SDD 15: ingredients come only from gathering, so the peaceful entry room must be enough for a recipe.
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var entry: Node3D = world.get_layout().get_entry_room()
	assert_not_null(entry, "combat room has an EntryRoom")
	var total: Dictionary[StringName, int] = {}
	for spot: GatheringSpot in world.get_gathering_spots():
		if not entry.is_ancestor_of(spot):
			continue
		while not spot.is_depleted():
			var bundle: Dictionary[StringName, int] = spot.harvest()
			for id: StringName in bundle:
				total[id] = total.get(id, 0) + bundle[id]
	var craftable: Array[StringName] = []
	for recipe: RecipeData in BOOK.recipes:
		var ok: bool = not recipe.ingredients.is_empty()
		for part: IngredientAmount in recipe.ingredients:
			if total.get(part.ingredient.id, 0) < part.amount:
				ok = false
		if ok:
			craftable.append(recipe.id)
	assert_gt(craftable.size(), 0, "entry room gathering %s crafts a recipe" % total)


func test_pentagram_opens_once_the_boss_is_beaten() -> void:
	var world: RoomWorld = _world(CATALOG.final_room, _node(MapNodeData.Kind.COMBAT, "final", true), [])
	watch_signals(world)
	var boss: WorldEnemy = _first(world, RoomRules.Role.BOSS)
	assert_false(world.enter_pentagram(), "guarded pentagram does nothing")
	_skip_grace(world)
	assert_true(world.trigger_encounter(boss))
	world.finish_fight(boss, true)
	assert_true(world.get_pentagram().is_active())
	assert_true(world.enter_pentagram())
	assert_signal_emitted(world, "pentagram_entered")


func test_perk_centrepiece_reports_its_kind() -> void:
	var world: RoomWorld = _world(CATALOG.cauldron_room, _node(MapNodeData.Kind.CAULDRON, "perk"), _next(2))
	watch_signals(world)
	assert_true(world.use_centrepiece())
	assert_signal_emitted_with_parameters(world, "centrepiece_used", [MapNodeData.Kind.CAULDRON])


func test_combat_stage_anchors_follow_the_actors() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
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
	assert_eq(stage.is_anchor_below(0), not world.get_fight_plan().is_depth(), "enemy badges stand above in depth only")
	await world.release_camera(0.0)
	assert_true(world.get_camera().is_following())
	assert_true(world.get_camera().lens_is_follow(), "the lens is the follow lens again")


func test_a_fight_in_the_open_room_is_staged_in_depth() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
	await world.frame_fight(guard, 0.0)
	assert_true(world.get_fight_plan().is_depth(), "the open combat room takes a depth formation")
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
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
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
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
	await world.frame_fight(guard, 0.0)
	world.end_fight_staging(true)
	assert_true(world.get_camera().is_following())
	assert_true(world.get_camera().lens_is_follow())
	assert_false(world.is_party_turned())
	assert_eq(world.get_fight_variant(), FightFormation.Variant.NONE)


func test_the_flat_row_keeps_the_old_camera() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var layout := FightLayoutSettings.new()
	layout.depth_enabled = false
	world.fight_layout = layout
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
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
	assert_true(stage.is_anchor_below(0), "enemy badges hang below in the row")


func test_a_spawn_takes_the_first_free_place_and_nobody_moves() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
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
	for i: int in before.size():
		assert_eq(guard.get_actors()[i].global_position, before[i], "nobody already standing moves")
	stage.free_spawned()


func test_a_spawn_without_places_fans_out_next_to_its_spawner() -> void:
	var world: RoomWorld = _world(CATALOG.combat_room, _node(MapNodeData.Kind.COMBAT, "here"), _next(2))
	var guard: WorldEnemy = _first(world, RoomRules.Role.GUARD)
	var stage := world.make_combat_stage(guard) as WorldCombatStage
	assert_true(stage.spawn_places.is_empty(), "no staged fight, no places")
	var near: PlaceholderBillboard = guard.get_actors()[0]
	stage.add_enemy_actor(guard.get_actors().size(), 0, null)
	var spawned: PlaceholderBillboard = stage.get_actor(guard.get_actors().size())
	assert_almost_eq(spawned.position, near.position + stage.spawn_offset, Vector3.ONE * 0.001)
	stage.free_spawned()
