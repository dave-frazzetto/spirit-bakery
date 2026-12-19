extends GutTest
## Proving a plan playable before it is built (RoomPlanCheck), on plans from hand-built sections.


func _good_plan(recipe: RoomRecipe, level: int = 3, doors: int = 2, perk: bool = false) -> RoomPlan:
	for s: int in 80:
		var plan: RoomPlan = RoomGenerator.generate(s, level, doors, perk, recipe)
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
