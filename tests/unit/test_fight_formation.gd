extends GutTest
## FightFormation: the flat row (fallback) and the two-row depth formation (enemies north of the party, front
## row first, back row shifted half a step), its mirror, the L-shaped footprint, spawn places and the planner's
## variant order. Numbers are in-test fixtures; the group size comes from the data.

const ENCOUNTER_DIR := "res://data/encounters/"
const S := 2.0   # enemy spacing used by the depth fixtures


func _largest_group() -> int:
	var largest: int = 1
	for file: String in ResourceLoader.list_directory(ENCOUNTER_DIR):
		var encounter := load(ENCOUNTER_DIR + file) as EncounterData
		if encounter != null:
			largest = maxi(largest, encounter.enemies.size())
	return largest


func _depth(count: int, mirrored: bool = false) -> Array[Vector2]:
	return FightFormation.depth_slot_offsets(count, 1.5, S, 1.8, 4.5, 2.0, mirrored)


func _settings() -> FightLayoutSettings:
	var s := FightLayoutSettings.new()
	s.spread_iterations = 3
	return s


func _request(count: int, walkable: Array[Rect2], obstacles: Array[Rect2] = [], s: FightLayoutSettings = null) -> FightPlanRequest:
	var r := FightPlanRequest.new()
	r.enemy_count = count
	r.settings = s if s != null else _settings()
	r.walkable = walkable
	r.obstacles = obstacles
	return r


# --- flat row (fallback) ---------------------------------------------------------------------------

func test_the_row_is_ordered_and_evenly_spaced_for_every_group_size() -> void:
	for count: int in range(1, _largest_group() + 1):
		var x: Array[Vector2] = FightFormation.row_slot_offsets(count, 1.5, 2.0, 3.0)
		assert_eq(x.size(), FightFormation.FIRST_ENEMY_INDEX + count)
		assert_almost_eq(x[FightFormation.WITCH_INDEX].x - x[FightFormation.OBI_INDEX].x, 1.5, 0.001, "Obi behind the witch")
		assert_almost_eq(x[FightFormation.FIRST_ENEMY_INDEX].x - x[FightFormation.WITCH_INDEX].x, 3.0, 0.001, "gap to the front enemy")
		for i: int in range(FightFormation.FIRST_ENEMY_INDEX + 1, x.size()):
			assert_almost_eq(x[i].x - x[i - 1].x, 2.0, 0.001, "enemies left to right, front to back")
		for v: Vector2 in x:
			assert_eq(v.y, 0.0, "one row on the ground")
		assert_almost_eq(x[x.size() - 1].x + x[FightFormation.OBI_INDEX].x, 0.0, 0.001, "centred on the anchor")


func test_the_anchor_moves_off_a_wall_onto_open_floor() -> void:
	var floor_rects: Array[Rect2] = [Rect2(-10, -5, 20, 10)]
	var wall: Array[Rect2] = [Rect2(-10, -5, 20, 0.5)]   # along the north edge
	var area: Rect2 = FightFormation.footprint_rects(FightFormation.row_slot_offsets(3, 1.5, 2.0, 3.0), 0.6, 1.0, false)[0]
	var preferred := Vector2(0, -4.5)                    # touched right at the wall
	assert_false(FightFormation.is_clear(Rect2(area.position + preferred, area.size), floor_rects, wall))
	var anchor: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5)
	assert_ne(anchor, Vector2.INF)
	assert_true(FightFormation.is_clear(Rect2(area.position + anchor, area.size), floor_rects, wall))
	assert_almost_eq(anchor.x, 0.0, 0.001, "moves the shortest way")
	assert_gt(anchor.y, preferred.y, "away from the wall")


func test_no_anchor_when_the_row_fits_nowhere() -> void:
	var corridor: Array[Rect2] = [Rect2(-10, -1, 20, 2)]
	var area: Rect2 = FightFormation.footprint_rects(FightFormation.row_slot_offsets(1, 1.5, 2.0, 3.0), 0.6, 1.0, false)[0]
	var none: Array[Rect2] = []
	assert_eq(FightFormation.choose_anchor(Vector2.ZERO, area, corridor, none, 5.0, 0.5), Vector2.INF)


func test_spread_factor_keeps_badges_apart() -> void:
	assert_eq(FightFormation.spread_factor([100.0, 400.0, 700.0], 216.0), 1.0, "already apart")
	assert_eq(FightFormation.spread_factor([500.0], 216.0), 1.0, "one badge")
	var f: float = FightFormation.spread_factor([300.0, 100.0, 200.0], 216.0)
	assert_almost_eq(f, 2.16, 0.001, "smallest gap 100 px must grow to 216")


func test_the_anchor_is_never_across_a_wall_from_the_witch() -> void:
	var floor_rects: Array[Rect2] = [Rect2(-10, -6, 20, 12)]
	var wall: Array[Rect2] = [Rect2(-10, -0.25, 20, 0.5)]
	var area: Rect2 = FightFormation.footprint_rects(FightFormation.row_slot_offsets(1, 1.5, 2.0, 3.0), 0.6, 0.3, false)[0]
	var witch := Vector2(0, -1.0)
	var preferred := Vector2(0, 1.5)
	var anywhere: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5)
	assert_gt(anywhere.y, 0.0, "without the glide check the far side wins")
	var reachable: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5,
			witch, Vector2.ZERO, wall)
	assert_ne(reachable, Vector2.INF)
	assert_lt(reachable.y, 0.0, "stays on the witch's side")
	assert_true(FightFormation.is_path_clear(witch, reachable, wall))
	assert_false(FightFormation.is_path_clear(witch, anywhere, wall), "the far spot is behind the wall")


# --- depth offsets ---------------------------------------------------------------------------------

func test_depth_rows_are_front_first_two_to_a_row() -> void:
	var expect_front: Dictionary = {1: 1, 2: 2, 3: 2, 4: 2}
	for count: int in range(1, 5):
		var o: Array[Vector2] = _depth(count)
		assert_eq(o.size(), FightFormation.FIRST_ENEMY_INDEX + count)
		var front := 0
		for i: int in range(FightFormation.FIRST_ENEMY_INDEX, o.size()):
			assert_lt(o[i].y, o[FightFormation.WITCH_INDEX].y, "enemies stand north of the party")
			if is_equal_approx(o[i].y, o[FightFormation.FIRST_ENEMY_INDEX].y):
				front += 1
				assert_lt(i, FightFormation.FIRST_ENEMY_INDEX + 2, "the front row is the first two in order")
		assert_eq(front, expect_front[count], "front row size for %d enemies" % count)
		assert_almost_eq(o[FightFormation.WITCH_INDEX].x - o[FightFormation.OBI_INDEX].x, 1.5, 0.001, "Obi beside the witch")
		assert_eq(o[FightFormation.WITCH_INDEX].y, o[FightFormation.OBI_INDEX].y, "party on one line")


func test_a_rear_enemy_is_never_directly_behind_a_front_one() -> void:
	for count: int in [3, 4]:
		var o: Array[Vector2] = _depth(count)
		var front_z: float = o[FightFormation.FIRST_ENEMY_INDEX].y
		for i: int in range(FightFormation.FIRST_ENEMY_INDEX, o.size()):
			if is_equal_approx(o[i].y, front_z):
				continue
			for j: int in range(FightFormation.FIRST_ENEMY_INDEX, o.size()):
				if is_equal_approx(o[j].y, front_z):
					assert_gte(absf(o[i].x - o[j].x), S * 0.5 - 0.001, "rear %d vs front %d" % [i, j])


func test_the_depth_formation_is_centred() -> void:
	for count: int in range(1, 5):
		var o: Array[Vector2] = _depth(count)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p: Vector2 in o:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		assert_almost_eq(lo.x + hi.x, 0.0, 0.001)
		assert_almost_eq(lo.y + hi.y, 0.0, 0.001)


func test_a_more_than_four_group_does_not_crash() -> void:
	assert_eq(_depth(6).size(), FightFormation.FIRST_ENEMY_INDEX + 6)
	assert_eq(_depth(0).size(), FightFormation.FIRST_ENEMY_INDEX)


func test_mirroring_negates_x_and_keeps_z() -> void:
	for count: int in range(1, 5):
		var a: Array[Vector2] = _depth(count)
		var b: Array[Vector2] = _depth(count, true)
		for i: int in a.size():
			assert_almost_eq(b[i].x, -a[i].x, 0.001)
			assert_almost_eq(b[i].y, a[i].y, 0.001)
		assert_lt(b[FightFormation.FIRST_ENEMY_INDEX].x, b[FightFormation.WITCH_INDEX].x, "enemies on the left")


func test_a_boss_scale_stretches_the_spans() -> void:
	var small: Array[Vector2] = FightFormation.depth_slot_offsets(2, 1.5, 2.0, 1.8, 4.5, 2.0, false)
	var big: Array[Vector2] = FightFormation.depth_slot_offsets(2, 1.5, 2.0 * 1.35, 1.8 * 1.35, 4.5 * 1.35, 2.0, false)
	var i: int = FightFormation.FIRST_ENEMY_INDEX
	assert_gt(big[i + 1].x - big[i].x, small[i + 1].x - small[i].x)
	assert_gt(big[FightFormation.WITCH_INDEX].y - big[i].y, small[FightFormation.WITCH_INDEX].y - small[i].y)


# --- footprint -------------------------------------------------------------------------------------

func test_mirrored_fits_where_only_the_other_side_of_the_floor_is_open() -> void:
	# An open band on the south (the party) and a narrow column at its far left going north: the enemy must
	# stand in the column, left of the witch, which only the mirrored formation allows.
	var floor_rects: Array[Rect2] = [Rect2(-12, -2, 20, 6), Rect2(-12, -14, 4, 12)]
	var s := _settings()
	s.depth_lateral_offset = 3.0
	s.comfort_margin = 0.3
	s.min_margin = 0.3
	s.search_radius = 14.0
	var request: FightPlanRequest = _request(1, floor_rects, [] as Array[Rect2], s)
	request.preferred = Vector2(-8, 0)
	var plan: FightPlan = FightFormation.plan(request)
	assert_eq(plan.variant, FightFormation.Variant.DEPTH_MIRRORED)
	var offsets: Array[Vector2] = plan.offsets
	var rects: Array[Rect2] = FightFormation.footprint_rects(offsets, s.half_depth, s.min_margin, true)
	assert_true(FightFormation.is_union_clear(rects, plan.centre, floor_rects, [] as Array[Rect2], s.search_step))


func test_a_solid_on_the_witch_path_rejects_a_centre() -> void:
	var floor_rects: Array[Rect2] = [Rect2(-10, -10, 20, 20)]
	var wall: Array[Rect2] = [Rect2(-10, -0.25, 20, 0.5)]
	var offsets: Array[Vector2] = _depth(1)
	var rects: Array[Rect2] = FightFormation.footprint_rects(offsets, 0.6, 0.3, true)
	var witch := Vector2(0, 5)
	var centre: Vector2 = FightFormation.choose_anchor_union(Vector2(0, -6), rects, floor_rects, [] as Array[Rect2], 14.0, 0.5,
			witch, offsets[FightFormation.WITCH_INDEX], wall)
	assert_ne(centre, Vector2.INF)
	if centre != Vector2.INF:
		assert_gt(centre.y + offsets[FightFormation.WITCH_INDEX].y, 0.0, "the witch's slot stays on her side")
		assert_true(FightFormation.is_path_clear(witch, centre + offsets[FightFormation.WITCH_INDEX], wall))


# --- spawn places ----------------------------------------------------------------------------------

func test_first_free_place_prefers_front_and_skips_crowded_places() -> void:
	var places: Array[Vector3] = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, -2), Vector3(-2, 0, -2), Vector3(0, 0, -2)]
	var none: Array[Vector3] = []
	assert_eq(FightFormation.first_free_place(places, none, 0.9, -1.0, 1.0), 0, "front first")
	var one: Array[Vector3] = [Vector3(-1, 0, 0)]
	assert_eq(FightFormation.first_free_place(places, one, 0.9, -1.0, 1.0), 1, "skips the occupied front place")
	var two: Array[Vector3] = [Vector3(-1, 0, 0), Vector3(1, 0, 0)]
	assert_eq(FightFormation.first_free_place(places, two, 0.9, -1.0, 1.0), 2, "front full, the back")


func test_a_rear_place_is_never_directly_behind_a_standing_front_enemy() -> void:
	var places: Array[Vector3] = [Vector3(0.5, 0, -2), Vector3(0, 0, -2), Vector3(3, 0, -2)]
	var lone: Array[Vector3] = [Vector3(0, 0, 0)]
	assert_eq(FightFormation.first_free_place(places, lone, 0.9, -1.0, 1.0), 2, "only the place clear of the front enemy")
	var full: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 0)]
	assert_eq(FightFormation.first_free_place([Vector3(0.2, 0, -2)] as Array[Vector3], full, 0.9, -1.0, 1.0), -1)


func test_plan_places_share_the_formations_centring() -> void:
	var s := _settings()
	s.depth_lateral_offset = 2.0
	var field: Array[Rect2] = [Rect2(-30, -30, 60, 60)]
	for count: int in [1, 2, 3]:
		var plan: FightPlan = FightFormation.plan(_request(count, field, [] as Array[Rect2], s))
		assert_eq(plan.variant, FightFormation.Variant.DEPTH)
		var foes: Array[Vector3] = plan.targets().slice(FightFormation.FIRST_ENEMY_INDEX)
		var places: Array[Vector3] = plan.place_targets()
		assert_eq(places.size(), 5)
		# Front flanks sit on the front row's z, the back places one row gap behind it, both in the plan's frame.
		var front_z: float = foes[0].z
		assert_almost_eq(places[0].z, front_z, 0.001)
		assert_almost_eq(places[2].z, front_z - s.depth_row_gap, 0.001)
		if count == 2:
			assert_almost_eq(places[0].x, foes[0].x, 0.001, "a flank coincides with a standing front enemy")
			assert_almost_eq(places[1].x, foes[1].x, 0.001)
		if count == 3:
			assert_almost_eq(places[4].x, foes[2].x, 0.001, "the back centre is where the third stands")
			assert_almost_eq(places[4].z, foes[2].z, 0.001)
		var split: float = plan.world_row_split_z()
		assert_lt(places[2].z, split)
		assert_gt(places[0].z, split)


# --- the planner -----------------------------------------------------------------------------------

func test_open_floor_gives_depth() -> void:
	var field: Array[Rect2] = [Rect2(-30, -30, 60, 60)]
	for count: int in range(1, 5):
		var plan: FightPlan = FightFormation.plan(_request(count, field))
		assert_eq(plan.variant, FightFormation.Variant.DEPTH)
		assert_true(plan.is_depth())
		assert_eq(plan.targets().size(), FightFormation.FIRST_ENEMY_INDEX + count)


func test_a_corridor_wide_enough_for_the_row_gives_row() -> void:
	var s := _settings()
	s.comfort_margin = 0.3
	s.min_margin = 0.3
	var corridor: Array[Rect2] = [Rect2(-30, -1.5, 60, 3)]
	var plan: FightPlan = FightFormation.plan(_request(2, corridor, [] as Array[Rect2], s))
	assert_eq(plan.variant, FightFormation.Variant.ROW)
	for o: Vector2 in plan.offsets:
		assert_eq(o.y, 0.0)


func test_a_floor_too_small_gives_none() -> void:
	var tiny: Array[Rect2] = [Rect2(-1, -1, 2, 2)]
	var plan: FightPlan = FightFormation.plan(_request(2, tiny))
	assert_eq(plan.variant, FightFormation.Variant.NONE)
	assert_eq(plan.centre, Vector2.INF)
	assert_true(plan.targets().is_empty())


func test_depth_can_be_switched_off() -> void:
	var s := _settings()
	s.depth_enabled = false
	var field: Array[Rect2] = [Rect2(-30, -30, 60, 60)]
	assert_eq(FightFormation.plan(_request(3, field, [] as Array[Rect2], s)).variant, FightFormation.Variant.ROW)


func test_an_enemy_that_stays_keeps_its_place_and_the_others_line_up_round_it() -> void:
	var floors: Array[Rect2] = [Rect2(-20, -20, 40, 40)]
	var request: FightPlanRequest = _request(1, floors)
	request.enemy_stays_at = Vector2(3.0, -2.0)
	for spread: float in [1.0, 1.3, 4.0]:
		var plan: FightPlan = FightFormation.plan(request, func(_v: int, _o: Array[Vector2], _c: Vector2) -> float: return spread)
		assert_ne(plan.variant, FightFormation.Variant.NONE)
		assert_almost_eq((plan.centre + plan.offsets[FightFormation.FIRST_ENEMY_INDEX]).distance_to(request.enemy_stays_at), 0.0, 0.001)
		var gap: float = plan.offsets[FightFormation.WITCH_INDEX].y - plan.offsets[FightFormation.FIRST_ENEMY_INDEX].y
		assert_almost_eq(gap, request.settings.depth_party_gap * request.size_scale, 0.001, "a wider formation does not push him away")


func test_the_spread_callable_widens_and_the_last_fitting_widening_is_kept() -> void:
	var field: Array[Rect2] = [Rect2(-30, -30, 60, 60)]
	var calls: Array[int] = [0]
	var spread := func(_variant: int, _offsets: Array[Vector2], _centre: Vector2) -> float:
		calls[0] += 1
		return 1.5 if calls[0] < 3 else 1.0
	var base: FightPlan = FightFormation.plan(_request(2, field))
	var plan: FightPlan = FightFormation.plan(_request(2, field), spread)
	assert_eq(calls[0], 3)
	assert_gt(plan.spacing_scale, 1.0)
	var i: int = FightFormation.FIRST_ENEMY_INDEX
	assert_gt(plan.offsets[i + 1].x - plan.offsets[i].x, base.offsets[i + 1].x - base.offsets[i].x)
	# A floor that fits attempt 0 only keeps that attempt.
	var small: Array[Rect2] = [Rect2(-9, -9, 18, 18)]
	var always := func(_v: int, _o: Array[Vector2], _c: Vector2) -> float:
		return 3.0
	var kept: FightPlan = FightFormation.plan(_request(2, small), always)
	assert_ne(kept.variant, FightFormation.Variant.NONE)


func test_the_returned_footprint_is_clear_at_its_centre() -> void:
	var s := _settings()
	var field: Array[Rect2] = [Rect2(-12, -9, 24, 14)]
	var wall: Array[Rect2] = [Rect2(-12, -9, 24, 0.5)]
	for count: int in range(1, 5):
		var plan: FightPlan = FightFormation.plan(_request(count, field, wall, s))
		if plan.variant == FightFormation.Variant.NONE:
			continue
		var rects: Array[Rect2] = FightFormation.footprint_rects(plan.offsets, s.half_depth, s.min_margin, plan.is_depth())
		assert_true(FightFormation.is_union_clear(rects, plan.centre, field, wall, s.search_step), "%d enemies" % count)
