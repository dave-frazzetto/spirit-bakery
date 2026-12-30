extends GutTest
## InnerWallPlan: which blocks become giant columns, how walls turn into rows, and the row on the far edge of the floor.


func _plan(walls: Array[Rect2], far: Array[Rect2] = []) -> InnerWallPlan:
	return InnerWallPlan.plan(walls, 1.5, far)


func test_only_blocks_wide_and_deep_enough_are_columns() -> void:
	var plan: InnerWallPlan = _plan([Rect2(0, 0, 1.5, 1.5), Rect2(5, 0, 2, 2), Rect2(10, 0, 1, 0.5), Rect2(15, 0, 3.5, 0.5)])
	assert_eq(plan.pillars, [Rect2(0, 0, 1.5, 1.5), Rect2(5, 0, 2, 2)] as Array[Rect2])
	assert_eq(plan.runs.size(), 2)


func test_a_wall_along_z_takes_one_piece_per_half_metre_far_to_near() -> void:
	var plan: InnerWallPlan = _plan([Rect2(-1, 2, 0.5, 3.5)])
	assert_true(plan.runs.is_empty())
	assert_eq(plan.posts.size(), 7)
	for i: int in plan.posts.size():
		assert_eq(plan.posts[i], Vector2(-0.75, 2.25 + i * 0.5))


func test_walls_back_to_back_make_one_row() -> void:
	var across: InnerWallPlan = _plan([Rect2(0, 0, 3.5, 0.5), Rect2(0, 0.5, 3.5, 0.5)])
	assert_eq(across.runs.size(), 1)
	assert_eq(across.runs[0].z, 0.75, "the near one")
	assert_eq([across.runs[0].from, across.runs[0].to], [0.0, 3.5])
	var along: InnerWallPlan = _plan([Rect2(0, 0, 0.5, 2), Rect2(0.5, 0, 0.5, 2)])
	assert_eq(along.posts.size(), 4)
	assert_eq(along.posts[0].x, 0.5, "between the two")


func test_only_the_far_edge_of_the_floor_gets_a_row() -> void:
	var floors: Array[Rect2] = [Rect2(0, 0, 10, 8)]
	var walls: Array[Rect2] = [Rect2(0, 0, 3, 0.5), Rect2(7, 0, 3, 0.5), Rect2(0, 7.5, 10, 0.5), Rect2(0, 0.5, 0.5, 7),
			Rect2(9.5, 0.5, 0.5, 7)]
	var far: Array[Rect2] = InnerWallPlan.far_walls(walls, PackedInt32Array(), floors)
	assert_eq(far, [walls[0], walls[1]] as Array[Rect2], "neither the near edge nor the sides")
	var plan: InnerWallPlan = _plan([], far)
	assert_eq(plan.far_runs.size(), 2, "the gap between them stays open")


func test_a_run_is_covered_without_reaching_far_past_it() -> void:
	var widths := PackedFloat32Array([1.6, 1.7])
	var narrow := PackedFloat32Array([0.9])
	for length: float in [0.5, 1.0, 1.5, 3.0, 7.5, 23.0]:
		var placed: Array[InnerWallPlan.Placed] = InnerWallPlan.fill(0.0, length, widths, narrow, 1.0, 0.2, 0.2, 7)
		var covered: float = 0.0
		var lowest: float = INF
		for piece: InnerWallPlan.Placed in placed:
			var width: float = [widths[piece.index], narrow[0], 1.0][piece.kind]
			assert_lt(piece.x - width * 0.5, maxf(covered, 0.0) + 0.21, "no hole in a run of %s" % length)
			covered = maxf(covered, piece.x + width * 0.5)
			lowest = minf(lowest, piece.x - width * 0.5)
		assert_gt(covered, length - 0.21, "a run of %s reaches its end" % length)
		assert_lt(covered, length + 0.46)
		assert_gt(lowest, -0.46)


func test_no_walls_give_an_empty_plan() -> void:
	var plan: InnerWallPlan = _plan([])
	assert_true(plan.runs.is_empty() and plan.posts.is_empty() and plan.far_runs.is_empty() and plan.pillars.is_empty())


func test_the_columns_round_the_shopkeeper_are_never_broken_off() -> void:
	var at: Array[Vector2] = [Vector2(20, -10)]
	assert_true(InnerWallPlan.stays_tall(Rect2(at[0] + Vector2(1.85, 1.85), Vector2.ONE * 1.5), at), "one of the four round him")
	assert_false(InnerWallPlan.stays_tall(Rect2(at[0] + Vector2(8, 0), Vector2.ONE * 1.5), at), "a column elsewhere")
	assert_false(InnerWallPlan.stays_tall(Rect2(0, 0, 1.5, 1.5), [] as Array[Vector2]), "a room without him")
