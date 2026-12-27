extends GutTest
## Proving a plan playable before it is built (RoomPlanCheck), on plans from hand-built sections.


func _good_plan(recipe: RoomRecipe, level: int = 3, doors: int = 2, perk: bool = false) -> RoomPlan:
	for s: int in 80:
		var plan: RoomPlan = RoomGenerator.generate(s, level, doors, perk, recipe, SectionKit.KIND)
		if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty():
			return plan
	return null


func test_a_generated_plan_passes() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	assert_not_null(_good_plan(recipe), "some seed gives a room that passes")
	assert_not_null(_good_plan(recipe, 5, 1, true), "and a perk room")


func test_a_door_that_does_not_match_the_links_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	plan.door_count = 3
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "exit doors" in p), "doors vs links")


func test_a_door_that_does_not_face_the_camera_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	for p: RoomPlan.Placed in plan.placed:
		for door: SectionInfo.Door in p.info.doors:
			door.front = door.pos + Vector2(1.8, 0)
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "face the camera" in p), "a turned door")


func test_a_door_with_floor_behind_it_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	for p: RoomPlan.Placed in plan.placed:
		if not p.info.doors.is_empty():
			var behind := RoomPlan.Placed.new()
			behind.info = SectionKit.chamber("behind", SectionInfo.Dir.NORTH)
			behind.offset = p.offset + Vector2(0, -10)
			plan.placed.append(behind)
			break
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "floor behind it" in p), "a section right behind the gate")


func test_sections_on_top_of_each_other_are_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	plan.placed[1].offset = plan.placed[0].offset
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "overlap" in p), "an overlap")


func test_a_wall_across_the_way_is_reported_as_unreachable() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	# A wall across the second section, walling the entry off from everything beyond.
	var second: RoomPlan.Placed = plan.placed[1]
	var r: Rect2 = second.info.floors[0]
	second.info.walls.append(Rect2(r.position, r.size))
	var problems: Array[String] = RoomPlanCheck.validate(plan, recipe)
	second.info.walls.pop_back()
	assert_true(problems.any(func(p: String) -> bool: return "cannot be reached" in p), "something is cut off: %s" % [problems])


func test_a_door_in_the_first_view_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	recipe.settings.spawn_view_half = Vector2(400, 400)
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "first view" in p), "everything is in a huge view")


func test_an_enemy_with_no_room_to_fight_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	recipe.settings.clearance_ratio = 1.01
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "open floor" in p), "no clearance")


func test_a_perk_room_without_a_feature_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe, 5, 1, true)
	plan.feature_index = -1
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "feature chamber" in p), "a perk room needs it")


func _good_final(recipe: RoomRecipe) -> RoomPlan:
	for s: int in 80:
		var plan: RoomPlan = RoomGenerator.generate(s, 7, 0, false, recipe, SectionKit.KIND, true)
		if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty():
			return plan
	return null


func test_a_final_room_with_its_boss_hall_passes() -> void:
	assert_not_null(_good_final(SectionKit.recipe()), "some seed gives a final room that passes")


func test_a_boss_section_in_any_other_room_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_plan(recipe)
	var hall: SectionInfo = SectionKit.boss_hall("hall", SectionInfo.Dir.NORTH)
	plan.placed[plan.placed.size() - 1].info = hall
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "only the final room holds the boss section" in p),
			"a boss section in a room that is not the final one")


func test_a_final_room_without_the_hall_or_its_boss_fight_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_final(recipe)
	plan.boss_encounter = null
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "no boss fight" in p), "no boss fight")
	plan.boss_index = -1
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "exactly one boss section" in p), "no hall on the plan")


func test_a_boss_hall_in_the_first_view_is_reported() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_final(recipe)
	recipe.settings.spawn_view_half = Vector2(400, 400)
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "boss or the pentagram is in the first view" in p), "boss in view")


func test_a_final_room_whose_table_always_has_a_well_must_have_one() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = _good_final(recipe)
	recipe.settings.final_scenario.stages[0].well_chance = 1.0
	assert_true(RoomPlanCheck.validate(plan, recipe).any(func(p: String) -> bool: return "always has a well" in p), "a final room without its well")
