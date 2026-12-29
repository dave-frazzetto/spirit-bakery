extends GutTest
## The edge fog's rule: fog over floor only, inner walls left alone.

var _floors: Array[Rect2] = [Rect2(0, 0, 10, 8)]


func test_a_wall_at_the_edge_spreads_fog_inward_only() -> void:
	var walls: Array[Rect2] = [Rect2(0, 0, 10, 0.5)]
	var plan: EdgeFogPlan.Plan = EdgeFogPlan.plan(walls, _floors, 1.0)
	assert_eq(plan.inner.size(), 0)
	assert_eq(plan.patches.size(), 1)
	var cover: Rect2 = plan.patches[0].cover
	assert_almost_eq(cover.position.y, 0.0, 0.001, "nothing out over the pit")
	assert_almost_eq(cover.end.y, 1.5, 0.001, "one metre over the floor")
	assert_eq(plan.patches[0].core, walls[0])


func test_a_wall_with_floor_all_round_is_inner() -> void:
	var walls: Array[Rect2] = [Rect2(4, 3, 2, 2), Rect2(0, 2, 0.5, 4)]
	var plan: EdgeFogPlan.Plan = EdgeFogPlan.plan(walls, _floors, 1.0)
	assert_eq(plan.inner, PackedInt32Array([0]))
	assert_eq(plan.patches.size(), 1)
	assert_almost_eq(plan.patches[0].cover.position.x, 0.0, 0.001)
	assert_almost_eq(plan.patches[0].cover.end.x, 1.5, 0.001)


func test_only_the_far_side_keeps_the_full_fog() -> void:
	# A far wall, a near wall, a left wall up to the far corner and a right one.
	var walls: Array[Rect2] = [Rect2(0.5, 0, 9, 0.5), Rect2(0.5, 7.5, 9, 0.5), Rect2(0, 0, 0.5, 8),
			Rect2(9.5, 1, 0.5, 3)]
	var plan: EdgeFogPlan.Plan = EdgeFogPlan.plan(walls, _floors, 1.0, 0.2)
	var open: Array[bool] = []
	for patch: EdgeFogPlan.Patch in plan.patches:
		open.append(patch.open)
	assert_eq(open, [false, true, true, true] as Array[bool])
	assert_almost_eq(plan.patches[0].cover.end.y, 1.5, 0.001)
	assert_almost_eq(plan.patches[1].cover.position.y, 7.3, 0.001, "the open reach")
