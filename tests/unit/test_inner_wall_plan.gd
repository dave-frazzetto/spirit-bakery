extends GutTest
## InnerWallPlan: which blocks become giant pillars and how touching walls join.


func _plan(walls: Array[Rect2]) -> InnerWallPlan:
	return InnerWallPlan.plan(walls, 1.5)


func test_only_blocks_wide_and_deep_enough_are_pillars() -> void:
	var plan: InnerWallPlan = _plan([Rect2(0, 0, 1.5, 1.5), Rect2(5, 0, 2, 2), Rect2(10, 0, 1, 0.5), Rect2(15, 0, 3.5, 0.5)])
	assert_eq(plan.pillars, [Rect2(0, 0, 1.5, 1.5), Rect2(5, 0, 2, 2)] as Array[Rect2])
	assert_eq(plan.groups.size(), 2)


func test_a_thin_run_covers_one_row_of_squares() -> void:
	var plan: InnerWallPlan = _plan([Rect2(-1, 2, 0.5, 3.5)])
	assert_eq(plan.groups[0].cells.size(), 7)
	for cell: Vector2i in plan.groups[0].cells:
		assert_eq(cell.x, -2)
	assert_eq(plan.groups[0].cells[0], Vector2i(-2, 4), "the far square comes first")


func test_back_to_back_walls_and_corners_join_and_a_gap_separates() -> void:
	var pair: Array[Rect2] = [Rect2(0, 0, 3.5, 0.5), Rect2(0, 0.5, 3.5, 0.5), Rect2(3.5, 0, 0.5, 2)]
	var apart := Rect2(0, 3, 3.5, 0.5)
	var plan: InnerWallPlan = _plan([pair[0], pair[1], pair[2], apart])
	assert_eq(plan.groups.size(), 2)
	assert_eq(plan.groups[0].walls.size(), 3)
	assert_eq(plan.groups[0].cells.size(), 7 + 7 + 4)
	assert_eq(plan.groups[1].walls, [apart] as Array[Rect2])


func test_no_walls_give_an_empty_plan() -> void:
	var plan: InnerWallPlan = _plan([])
	assert_true(plan.groups.is_empty() and plan.pillars.is_empty())
