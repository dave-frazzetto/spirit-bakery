extends GutTest
## The stitching rules (ADR room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe) on hand-built
## sections: sockets join facing each other, nothing overlaps, the room has the doors, fights and feature its node
## promises, and one seed gives one room. No scene, no shipped data.


func _plan(seed_value: int, level: int = 3, doors: int = 2, perk: bool = false) -> RoomPlan:
	return RoomGenerator.generate(seed_value, level, doors, perk, SectionKit.recipe(), SectionKit.KIND)


func _first_plan(level: int, doors: int, perk: bool) -> RoomPlan:
	for s: int in 40:
		var plan: RoomPlan = _plan(s, level, doors, perk)
		if plan != null:
			return plan
	return null


func _signature(plan: RoomPlan) -> String:
	var parts: Array[String] = []
	for p: RoomPlan.Placed in plan.placed:
		parts.append("%s@%s" % [p.info.id, p.offset])
	return ",".join(parts)


func test_one_seed_gives_one_room() -> void:
	for s: int in 8:
		var a: RoomPlan = _plan(s)
		var b: RoomPlan = _plan(s)
		assert_eq(a == null, b == null, "seed %d: both build or both fail" % s)
		if a != null:
			assert_eq(_signature(a), _signature(b), "seed %d: same sections at the same places" % s)
			assert_eq(a.door_slots, b.door_slots, "seed %d: same door slots" % s)


func test_different_seeds_give_different_rooms() -> void:
	var seen: Dictionary[String, bool] = {}
	for s: int in 20:
		var plan: RoomPlan = _plan(s)
		if plan != null:
			seen[_signature(plan)] = true
	assert_gt(seen.size(), 5, "twenty seeds give several different layouts")


func test_sections_join_at_matching_sockets_and_never_overlap() -> void:
	var built: int = 0
	for s: int in 30:
		var plan: RoomPlan = _plan(s)
		if plan == null:
			continue
		built += 1
		var used: int = 0
		for p: RoomPlan.Placed in plan.placed:
			for flag: bool in p.used:
				if flag:
					used += 1
		assert_eq(used, 2 * (plan.placed.size() - 1), "seed %d: every joint uses two sockets" % s)
		for i: int in range(1, plan.placed.size()):
			var child: RoomPlan.Placed = plan.placed[i]
			var parent: RoomPlan.Placed = plan.placed[child.parent]
			var touching: bool = false
			for sc: SectionInfo.Socket in child.info.sockets:
				for sp: SectionInfo.Socket in parent.info.sockets:
					if child.world(sc.pos).is_equal_approx(parent.world(sp.pos)) and sc.dir == SectionInfo.opposite(sp.dir):
						touching = true
			assert_true(touching, "seed %d: section %d sits on a socket of its parent, facing it" % [s, i])
		var floors: Array[Rect2] = plan.world_floors()
		for a: int in floors.size():
			for b: int in range(a + 1, floors.size()):
				assert_false(floors[a].intersects(floors[b]), "seed %d: two sections overlap" % s)
	assert_gt(built, 10, "most seeds build a room")


func test_the_room_has_the_doors_and_fights_the_node_promises() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for doors: int in [1, 2]:
		for level: int in [2, 4, 7]:
			var plan: RoomPlan = _first_plan(level, doors, false)
			assert_not_null(plan, "a room for %d doors at level %d" % [doors, level])
			if plan == null:
				continue
			assert_eq(plan.door_slots.size(), doors, "one exit door per link")
			var slots: Array = plan.door_slots.values()
			slots.sort()
			assert_eq(slots, range(doors), "door slots 0..n-1, each once")
			assert_eq(plan.guard_encounters.size(), doors, "each door has a guard encounter")
			assert_eq(plan.optional_picks.size(), recipe.stage_for(SectionKit.KIND, level).fights.x - 1, "optional enemies fill the fight count")
			assert_eq(plan.feature_index, -1, "a combat room has no feature chamber")


func test_a_perk_room_has_a_deep_feature_behind_a_branch() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var found: int = 0
	for s: int in 40:
		var plan: RoomPlan = _plan(s, 4, 2, true)
		if plan == null:
			continue
		found += 1
		assert_gte(plan.feature_index, 0, "seed %d: the feature chamber exists" % s)
		var way: Array[int] = plan.way_to(plan.feature_index)
		assert_gte(way.size() - 1, recipe.settings.feature_min_depth, "seed %d: the feature is deep" % s)
		var branch: bool = false
		for index: int in way:
			if index != plan.feature_index and plan.placed[index].info.sockets.size() >= 3:
				branch = true
		assert_true(branch, "seed %d: a hub lies on the way to the feature" % s)
	assert_gt(found, 5, "perk rooms build")


func test_encounters_do_not_repeat_inside_a_room() -> void:
	var plan: RoomPlan = _first_plan(4, 2, false)
	assert_not_null(plan)
	if plan == null:
		return
	var seen: Array[EncounterData] = []
	for slot: Vector2i in plan.guard_encounters:
		seen.append(plan.guard_encounters[slot])
	for slot: Vector2i in plan.optional_picks:
		seen.append(plan.optional_picks[slot])
	for i: int in seen.size():
		for j: int in range(i + 1, seen.size()):
			assert_ne(seen[i], seen[j], "no encounter twice in one room")


func test_a_blocker_is_picked_when_the_leg_asks_for_one() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for stage: RoomStage in recipe.settings.scenarios[0].stages:
		stage.blocker_chance = 1.0
	var with_blocker: int = 0
	var rooms: int = 0
	for s: int in 40:
		var plan: RoomPlan = RoomGenerator.generate(s, 5, 1, true, recipe, SectionKit.KIND)
		if plan == null:
			continue
		rooms += 1
		for slot: Vector2i in plan.optional_picks:
			if plan.placed[slot.x].info.optionals[slot.y].flag:
				with_blocker += 1
				break
	assert_gt(rooms, 5, "rooms build")
	assert_gt(with_blocker, 0, "a gate with a blocker shows up when every leg asks for one")


func test_the_room_seed_is_fixed_per_run_and_node() -> void:
	assert_eq(RoomSeed.for_node(5, &"n1", 0), RoomSeed.for_node(5, &"n1", 0), "same run, node, attempt: same seed")
	assert_ne(RoomSeed.for_node(5, &"n1", 0), RoomSeed.for_node(6, &"n1", 0), "another run: another seed")
	assert_ne(RoomSeed.for_node(5, &"n1", 0), RoomSeed.for_node(5, &"n2", 0), "another node: another seed")
	assert_ne(RoomSeed.for_node(5, &"n1", 0), RoomSeed.for_node(5, &"n1", 1), "another attempt: another seed")


func test_no_library_or_entry_means_no_room() -> void:
	var recipe := RoomRecipe.new()
	assert_null(RoomGenerator.generate(1, 2, 1, false, recipe, SectionKit.KIND), "no library, no room")
	recipe.library = SectionLibrary.from_infos([] as Array[SectionInfo])
	recipe.settings = SectionKit.settings()
	assert_null(RoomGenerator.generate(1, 2, 1, false, recipe, SectionKit.KIND), "no entry section, no room")


func test_a_recipe_without_generation_settings_is_an_error_not_a_crash() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	recipe.settings = null
	assert_null(RoomGenerator.generate(1, 2, 1, false, recipe, SectionKit.KIND), "no settings, no room")
	assert_push_error("no generation settings")


func test_the_planner_finds_a_passing_room_and_is_deterministic() -> void:
	var node := MapNodeData.new()
	node.id = &"planned"
	node.kind = SectionKit.KIND
	node.level = 3
	node.recipe = SectionKit.recipe()
	var a: RoomPlanner.Planned = RoomPlanner.plan(node, 2, 11)
	var b: RoomPlanner.Planned = RoomPlanner.plan(node, 2, 11)
	assert_not_null(a, "a node with a recipe gets a plan")
	assert_eq(a.seed_value, b.seed_value, "the same run seed, the same room seed")
	assert_gte(a.attempts, 1)
	assert_eq(RoomPlanCheck.validate(a.plan, node.recipe).size(), 0, "the plan passes the check")
	assert_eq(RoomPlanner.plan(node, 2, 11, 12345).seed_value, 12345, "an override plans from exactly that seed")
	node.recipe = null
	assert_null(RoomPlanner.plan(node, 2, 11), "no recipe, no plan")


func test_the_final_room_ends_in_the_boss_hall_and_follows_its_own_table() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var finals: int = 0
	for s: int in 40:
		var plan: RoomPlan = RoomGenerator.generate(s, 7, 0, false, recipe, SectionKit.KIND, true)
		if plan == null:
			continue
		finals += 1
		var halls: int = 0
		for p: RoomPlan.Placed in plan.placed:
			if p.info.has_role("boss"):
				halls += 1
		assert_true(plan.final, "the plan knows it is the final room")
		assert_eq(halls, 1, "seed %d: exactly one boss section" % s)
		assert_gte(plan.boss_index, 0, "seed %d: it is on the plan" % s)
		assert_gte(plan.way_to(plan.boss_index).size() - 1, recipe.settings.boss_min_depth, "seed %d: the hall is deep" % s)
		assert_not_null(plan.boss_encounter, "seed %d: the boss section names the boss fight" % s)
		assert_eq(plan.optional_picks.size(), recipe.settings.final_scenario.stages[0].fights.x - 1,
				"seed %d: the boss is one fight, the rest are optional enemies of the final table" % s)
		assert_false(plan.optional_picks.values().has(plan.boss_encounter), "seed %d: the boss fight is not an optional one" % s)
	assert_gt(finals, 10, "final rooms build")


func test_no_other_room_ever_holds_a_boss_section() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var rooms: int = 0
	for s: int in 60:
		for perk: bool in [false, true]:
			var plan: RoomPlan = RoomGenerator.generate(s, 5, 2, perk, recipe, SectionKit.KIND)
			if plan == null:
				continue
			rooms += 1
			assert_false(plan.final)
			assert_eq(plan.boss_index, -1, "seed %d: no boss hall on the plan" % s)
			for p: RoomPlan.Placed in plan.placed:
				assert_false(p.info.has_role("boss"), "seed %d: %s is a boss section in a room that is not the final one" % [s, p.info.id])
	assert_gt(rooms, 30, "plenty of rooms were checked")


func test_a_final_room_without_a_boss_section_cannot_be_built() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var kept: Array[SectionInfo] = []
	for info: SectionInfo in SectionKit.infos():
		if not info.has_role("boss"):
			kept.append(info)
	recipe.library = SectionLibrary.from_infos(kept)
	for s: int in 10:
		assert_null(RoomGenerator.generate(s, 7, 0, false, recipe, SectionKit.KIND, true), "seed %d: no hall, no final room" % s)


func test_a_miniboss_room_ends_in_one_den_with_a_hard_fight_and_keeps_its_normal_fights() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var rooms: int = 0
	for s: int in 40:
		var plan: RoomPlan = RoomGenerator.generate(s, 4, 2, false, recipe, MapNodeData.Kind.MINIBOSS)
		if plan == null:
			continue
		rooms += 1
		var dens: int = 0
		for p: RoomPlan.Placed in plan.placed:
			if p.info.has_role("miniboss"):
				dens += 1
		assert_true(plan.den, "the plan knows it is a miniboss room")
		assert_eq(dens, 1, "seed %d: exactly one den section" % s)
		assert_gte(plan.miniboss_index, 0, "seed %d: it is on the plan" % s)
		assert_gte(plan.way_to(plan.miniboss_index).size() - 1, recipe.settings.miniboss_min_depth, "seed %d: the den is deep" % s)
		assert_not_null(plan.miniboss_encounter, "seed %d: the ramp gave the den its fight" % s)
		assert_eq(String(plan.miniboss_encounter.resource_name), "hard", "seed %d: a miniboss-only entry" % s)
		assert_false(plan.guard_encounters.values().has(plan.miniboss_encounter), "seed %d: not a guard's fight" % s)
		assert_false(plan.optional_picks.values().has(plan.miniboss_encounter), "seed %d: not an optional enemy's fight" % s)
		assert_eq(plan.guard_encounters.size(), 2, "seed %d: a guard at each door as in any room" % s)
		assert_eq(RoomPlanCheck.validate(plan, recipe).size(), 0, "seed %d: the plan passes the check" % s)
	assert_gt(rooms, 15, "miniboss rooms build")


func test_no_other_room_ever_holds_a_den_and_the_ramp_never_hands_the_hard_fight_to_a_door() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var rooms: int = 0
	for s: int in 60:
		for perk: bool in [false, true]:
			var plan: RoomPlan = RoomGenerator.generate(s, 5, 2, perk, recipe, SectionKit.KIND)
			if plan == null:
				continue
			rooms += 1
			assert_false(plan.den)
			assert_eq(plan.miniboss_index, -1, "seed %d: no den on the plan" % s)
			assert_null(plan.miniboss_encounter)
			for p: RoomPlan.Placed in plan.placed:
				assert_false(p.info.has_role("miniboss"), "seed %d: %s is a den in a room that is not a miniboss room" % [s, p.info.id])
			for encounter: EncounterData in plan.guard_encounters.values():
				assert_ne(String(encounter.resource_name), "hard", "seed %d: a guard never fights the hard encounter" % s)
	assert_gt(rooms, 30, "plenty of rooms were checked")
