extends GutTest
## Where the floor edge goes: the near side and the two sides get pieces, the far side and gates in use none.

var _one: Array[Rect2] = [Rect2(0, 0, 10, 8)]


func _of(runs: Array[FloorEdgePlan.Run], side: FloorEdgePlan.Edge) -> Array[FloorEdgePlan.Run]:
	return runs.filter(func(run: FloorEdgePlan.Run) -> bool: return run.side == side)


func test_the_near_side_and_both_sides_get_a_run_and_the_far_side_none() -> void:
	var runs: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(_one)
	assert_eq(runs.size(), 3)
	var near: FloorEdgePlan.Run = _of(runs, FloorEdgePlan.Edge.NEAR)[0]
	assert_eq([near.line, near.from, near.to], [8.0, 0.0, 10.0])
	assert_eq(_of(runs, FloorEdgePlan.Edge.LEFT)[0].line, 0.0)
	assert_eq(_of(runs, FloorEdgePlan.Edge.RIGHT)[0].line, 10.0)
	assert_eq(FloorEdgePlan.corners(runs), [Vector3(0, 8, -1), Vector3(10, 8, 1)] as Array[Vector3])


func test_where_the_floor_goes_on_there_is_no_edge() -> void:
	# A corridor leaving the room towards the camera and one to the right.
	var floors: Array[Rect2] = [_one[0], Rect2(4, 8, 2, 4), Rect2(10, 2, 3, 2)]
	var runs: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(floors)
	var near: Array[float] = []
	for run: FloorEdgePlan.Run in _of(runs, FloorEdgePlan.Edge.NEAR):
		if run.line == 8.0:
			near.append_array([run.from, run.to])
	assert_eq(near, [0.0, 4.0, 6.0, 10.0] as Array[float])
	for run: FloorEdgePlan.Run in _of(runs, FloorEdgePlan.Edge.RIGHT):
		if run.line == 10.0:
			assert_true(run.to <= 2.0 or run.from >= 4.0, "open where the corridor leaves")


func test_two_floors_side_by_side_share_one_edge() -> void:
	var floors: Array[Rect2] = [Rect2(0, 0, 5, 8), Rect2(5, 0, 5, 8)]
	var runs: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(floors)
	assert_eq(runs.size(), 3)
	assert_eq(_of(runs, FloorEdgePlan.Edge.NEAR)[0].to, 10.0)


func test_no_edge_in_front_of_a_gate_in_use() -> void:
	var gate: Array[Rect2] = [Rect2(4, 7.5, 2, 0.5)]
	var near: Array[FloorEdgePlan.Run] = _of(FloorEdgePlan.runs(_one, gate), FloorEdgePlan.Edge.NEAR)
	assert_eq(near.size(), 2)
	assert_eq([near[0].to, near[1].from], [4.0, 6.0])


func test_near_pieces_cover_the_run_and_stay_inside_it() -> void:
	var starts: PackedFloat32Array = FloorEdgePlan.tile_starts(1.0, 4.5)
	assert_eq(starts.size(), 4)
	assert_eq(starts[0], 1.0)
	assert_almost_eq(starts[-1] + 1.0, 4.5, 0.001)
	for i: int in starts.size() - 1:
		assert_true(starts[i + 1] - starts[i] <= 1.0, "no gap")


func test_the_band_lies_on_whole_pieces_without_a_gap_and_is_cut_off_at_the_end() -> void:
	assert_eq(FloorEdgePlan.band_spans(1.0, 3.5),
			PackedVector2Array([Vector2(1.0, 2.0), Vector2(2.0, 3.0), Vector2(3.0, 3.5)]))
	assert_eq(FloorEdgePlan.band_spans(0.0, 0.5), PackedVector2Array([Vector2(0.0, 0.5)]))


func test_the_band_thins_out_only_towards_an_end_in_the_fog() -> void:
	var run: FloorEdgePlan.Run = _of(FloorEdgePlan.runs(_one), FloorEdgePlan.Edge.NEAR)[0]
	var share: Callable = func(along: float, from: bool, to: bool) -> float:
		return FloorEdgePlan.band_share(along, run, from, to, 3.0, 0.25)
	assert_eq(share.call(0.0, false, false), 1.0, "no fog, straight to the end")
	assert_almost_eq(share.call(0.0, true, false), 0.25, 0.001)
	assert_eq(share.call(10.0, true, false), 1.0, "the other end has none")
	assert_almost_eq(share.call(10.0, true, true), 0.25, 0.001)
	assert_eq(share.call(5.0, true, true), 1.0, "all of it in the middle")
	assert_lt(share.call(1.0, true, true), share.call(2.0, true, true), "rising all the way")


func test_the_lip_is_ragged_stays_in_bounds_and_is_the_same_every_time() -> void:
	var widths: PackedFloat32Array = FloorEdgePlan.lip_widths(10.0, 0.4, 7)
	assert_eq(widths.size(), 80)
	assert_eq(widths, FloorEdgePlan.lip_widths(10.0, 0.4, 7))
	var different: Dictionary[float, bool] = {}
	for width: float in widths:
		assert_between(width, 0.0, 0.4 + 0.001)
		different[width] = true
	assert_gt(different.size(), 3, "irregular")
	assert_lt(widths[0], 0.2, "narrows at the end")


func test_a_far_run_is_found_on_request() -> void:
	# A corridor leaves to the north.
	var floors: Array[Rect2] = [_one[0], Rect2(4, -4, 2, 4)]
	var found: Array[Array] = []
	for run: FloorEdgePlan.Run in FloorEdgePlan.runs(floors, [], [FloorEdgePlan.Edge.FAR]):
		found.append([run.line, run.from, run.to])
	assert_eq(found, [[0.0, 0.0, 4.0], [0.0, 6.0, 10.0], [-4.0, 4.0, 6.0]] as Array[Array])


func test_what_sticks_out_of_the_fog_stands_on_free_floor_beside_the_border() -> void:
	var edges: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(_one, [],
			[FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT, FloorEdgePlan.Edge.FAR])
	var blocked: Array[Rect2] = [Rect2(0, 0, 2, 4)]
	var clear: Array[Vector3] = [Vector3(9, 4, 1.5)]
	var made: Array[PackedVector2Array] = []
	for i: int in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		made.append(FloorEdgePlan.through_fog(edges, _one, blocked, clear, Vector2(0.5, 1.0), 0.5, 1.0, rng))
	assert_eq(made[0], made[1], "the same every time")
	assert_gt(made[0].size(), 5)
	for at: Vector2 in made[0]:
		assert_true(_one[0].has_point(at) and not blocked[0].has_point(at))
		assert_gte(at.distance_to(Vector2(9, 4)), 1.5)
		assert_between(minf(minf(at.x, 10.0 - at.x), at.y), 0.0, 1.001, "beside a fogged border")
	assert_eq(FloorEdgePlan.through_fog(edges, _one, blocked, clear, Vector2(0.5, 1.0), 0.5, 0.0,
			RandomNumberGenerator.new()).size(), 0, "no share, none")
