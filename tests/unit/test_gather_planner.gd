extends GutTest
## GatherPlanner: which spots of a planned room stay and how often each can be used (ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total). Hand-built plans and sections only.


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _sum(uses: Array[int]) -> int:
	return uses.reduce(func(sum: int, one: int) -> int: return sum + one, 0)


func _place(plan: RoomPlan, info: SectionInfo, at: Vector2, parent: int) -> int:
	var p := RoomPlan.Placed.new()
	p.info = info
	p.offset = at
	p.parent = parent
	for socket: SectionInfo.Socket in info.sockets:
		p.used.append(false)
	plan.placed.append(p)
	return plan.placed.size() - 1


func _section(roles: Array[String], spots: Array[SectionInfo.Slot]) -> SectionInfo:
	var info: SectionInfo = SectionKit.make("s", roles, Vector2(10, 10))
	info.spots = spots
	return info


## An entrance with two spots, a way of two corridors with a spot each to the door, a side branch of two dead-end
## chambers (two spots and one spot) and a feature chamber with its own spot.
func _plan() -> RoomPlan:
	var plan := RoomPlan.new()
	var slot := func(x: float, always: bool = false) -> SectionInfo.Slot: return SectionKit.slot(x, 0, not always, always)
	var entry: int = _place(plan, _section(["entry"], [slot.call(-2.0), slot.call(2.0)]), Vector2.ZERO, -1)
	var first: int = _place(plan, _section(["corridor"], [slot.call(0.0)]), Vector2(20, 0), entry)
	var second: int = _place(plan, _section(["corridor"], [slot.call(0.0)]), Vector2(40, 0), first)
	_place(plan, SectionKit.door_bay("door", SectionInfo.Dir.WEST), Vector2(60, 0), second)
	_place(plan, _section(["chamber"], [slot.call(0.0), slot.call(1.0)]), Vector2(20, 30), first)
	_place(plan, _section(["chamber"], [slot.call(0.0)]), Vector2(40, -30), second)
	plan.feature_index = _place(plan, _section(["feature"], [slot.call(0.0, true)]), Vector2(0, 40), entry)
	return plan


func _decide(plan: RoomPlan, seed_value: int, spots: int, total: int, well: float = 0.0) -> void:
	var stage := RoomStage.new()
	stage.gather_spots = Vector2i(spots, spots)
	stage.gather_total = Vector2i(total, total)
	stage.well_chance = well
	GatherPlanner.decide(plan, stage, GenerationSettings.new(), _rng(seed_value))


func test_the_uses_add_up_to_the_total_within_the_limits() -> void:
	var seen: Dictionary[int, bool] = {}
	for seed_value: int in 40:
		for count: int in [4, 6]:
			for total: int in range(count, count * 3 + 1):
				var uses: Array[int] = GatherPlanner.split_uses(total, count, Vector2i(1, 3), _rng(seed_value))
				assert_eq(uses.size(), count)
				assert_eq(_sum(uses), total, "%d over %d spots" % [total, count])
				for one: int in uses:
					assert_between(one, 1, 3)
					seen[one] = true
	assert_eq(seen.size(), 3, "1, 2 and 3 uses all come up")
	assert_eq(_sum(GatherPlanner.split_uses(14, 4, Vector2i(1, 3), _rng(1))), 12, "too few spots: all of them full")
	assert_eq(GatherPlanner.split_uses(9, 5, Vector2i(1, 3), _rng(7)), GatherPlanner.split_uses(9, 5, Vector2i(1, 3), _rng(7)),
			"the same seed deals the same")


func test_one_spot_at_the_entrance_and_the_feature_s_always_stay() -> void:
	var chosen: Dictionary[Vector2i, bool] = {}
	for seed_value: int in 30:
		var plan: RoomPlan = _plan()
		_decide(plan, seed_value, 5, 10)
		var at_entrance: Array = plan.spot_uses.keys().filter(func(key: Vector2i) -> bool: return key.x == 0)
		assert_eq(at_entrance.size(), 1, "seed %d: one spot at the entrance" % seed_value)
		chosen[at_entrance[0]] = true
		assert_true(plan.spot_uses.has(Vector2i(plan.feature_index, 0)), "the feature's own spot")
		assert_eq(plan.spot_uses.size(), 5)
		assert_eq(_sum(plan.spot_uses.values() as Array[int]), 10)
		assert_eq(plan.gather_shortfall(), 0)
	assert_eq(chosen.size(), 2, "either of the entrance's places")


func test_side_paths_come_before_the_way_and_apart_before_together() -> void:
	var settings := GenerationSettings.new()
	settings.spot_variety = 0.0
	var stage := RoomStage.new()
	stage.gather_spots = Vector2i(4, 4)
	stage.well_chance = 0.0
	for seed_value: int in 10:
		var plan: RoomPlan = _plan()
		GatherPlanner.decide(plan, stage, settings, _rng(seed_value))
		var sections: Array = plan.spot_uses.keys().map(func(key: Vector2i) -> int: return key.x)
		sections.sort()
		assert_eq(sections, [0, 4, 5, plan.feature_index], "both dead ends, one spot in each, none on the way to the door")


func test_detours_count_the_sections_off_the_way_to_the_doors() -> void:
	var plan: RoomPlan = _plan()
	var deeper: int = _place(plan, _section(["chamber"], []), Vector2(20, 60), 4)
	assert_eq(GatherPlanner.detours(plan), [0, 0, 0, 0, 1, 1, 1, 2] as Array[int])
	plan.boss_index = deeper
	assert_eq(GatherPlanner.detours(plan)[4], 0, "the way to the boss is no detour")


func test_too_few_places_give_more_uses_each_and_report_what_is_missing() -> void:
	var plan: RoomPlan = _plan()
	_decide(plan, 3, 12, 14)
	assert_eq(plan.spot_uses.size(), 7, "every place, but one of the entrance's two")
	assert_eq(plan.gather_shortfall(), 0)
	plan = _plan()
	_decide(plan, 3, 12, 25)
	for key: Vector2i in plan.spot_uses:
		assert_eq(plan.spot_uses[key], 3)
	assert_eq(plan.gather_shortfall(), 25 - 21, "reported, not silent")


func test_a_well_takes_a_place_and_nothing_from_the_total() -> void:
	for seed_value: int in 20:
		var plan: RoomPlan = _plan()
		_decide(plan, seed_value, 5, 12, 1.0)
		assert_true(plan.kept_spots.has(plan.well), "seed %d: the well's place stays" % seed_value)
		assert_false(plan.spot_uses.has(plan.well), "it is no gathering spot")
		assert_gt(plan.well.x, 0, "never at the entrance")
		assert_eq(plan.spot_uses.size(), 5)
		assert_eq(_sum(plan.spot_uses.values() as Array[int]), 12)


func test_a_total_smaller_than_the_spot_count_leaves_spots_out() -> void:
	var plan: RoomPlan = _plan()
	_decide(plan, 1, 6, 3)
	assert_eq(plan.spot_uses.size(), 3)
	assert_eq(plan.spot_uses.values() as Array[int], [1, 1, 1] as Array[int])


func test_generated_rooms_keep_the_rule() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for stage: RoomStage in recipe.settings.scenarios[0].stages:
		stage.gather_total = Vector2i(9, 12)
	var rooms: int = 0
	for s: int in 40:
		var plan: RoomPlan = RoomGenerator.generate(s, 3, 1, false, recipe, SectionKit.KIND)
		if plan == null:
			continue
		rooms += 1
		assert_between(plan.gather_total, 9, 12)
		assert_eq(_sum(plan.spot_uses.values() as Array[int]) + plan.gather_shortfall(), plan.gather_total, "seed %d" % s)
		assert_eq(plan.spot_uses.keys().filter(func(key: Vector2i) -> bool: return key.x == 0).size(), 1)
	assert_gt(rooms, 10)
