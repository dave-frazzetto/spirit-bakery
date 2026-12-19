extends GutTest
## The walk grid: where the witch can go on ground rectangles minus walls (grown by her radius).


func _grid(walls: Array[Rect2]) -> WalkGrid:
	return WalkGrid.new([Rect2(0, 0, 20, 10)] as Array[Rect2], walls)


func test_open_ground_is_all_reachable() -> void:
	var grid: WalkGrid = _grid([] as Array[Rect2])
	assert_true(grid.flood(Vector2(2, 5)), "the start is on the ground")
	assert_true(grid.reached(Vector2(18, 5), 0.5), "the far end is reachable")
	assert_false(grid.reached(Vector2(40, 40), 0.5), "off the ground is not")


func test_a_wall_across_closes_the_way() -> void:
	var grid: WalkGrid = _grid([Rect2(9.5, 0, 1.0, 10)] as Array[Rect2])
	assert_true(grid.flood(Vector2(2, 5)))
	assert_false(grid.reached(Vector2(18, 5), 0.5), "a wall across the whole width cuts the room in two")


func test_a_gap_must_fit_the_witch() -> void:
	var narrow: WalkGrid = _grid([Rect2(9.5, 0, 1.0, 4.5), Rect2(9.5, 5.5, 1.0, 4.5)] as Array[Rect2])
	narrow.flood(Vector2(2, 5))
	assert_false(narrow.reached(Vector2(18, 5), 0.5), "a one metre gap is too narrow once the walls are grown by her radius")
	var wide: WalkGrid = _grid([Rect2(9.5, 0, 1.0, 3.5), Rect2(9.5, 6.5, 1.0, 3.5)] as Array[Rect2])
	wide.flood(Vector2(2, 5))
	assert_true(wide.reached(Vector2(18, 5), 0.5), "a three metre gap lets her through")


func test_open_ratio_counts_ground_without_walls() -> void:
	var grid: WalkGrid = _grid([Rect2(0, 0, 20, 2)] as Array[Rect2])
	assert_almost_eq(grid.open_ratio(Vector2(10, 7), 2.0), 1.0, 0.05, "clear ground in the middle")
	assert_lt(grid.open_ratio(Vector2(10, 1.0), 2.0), 0.5, "a spot in the wall is mostly closed")
	assert_lt(grid.open_ratio(Vector2(10, 0.2), 3.0), 0.6, "the edge of the ground loses the part beyond it")


func test_a_start_off_the_ground_finds_the_nearest_free_cell_or_fails() -> void:
	var grid: WalkGrid = _grid([] as Array[Rect2])
	assert_true(grid.flood(Vector2(10, 10.7)), "a start just outside the ground snaps to it")
	assert_false(grid.flood(Vector2(10, 30)), "a start far away finds nothing")
