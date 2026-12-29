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


func test_far_and_side_walls_have_their_own_fog_and_near_ones_are_told_apart() -> void:
	# A far wall, a near wall, a left wall up to the far corner and a right one.
	var walls: Array[Rect2] = [Rect2(0.5, 0, 9, 0.5), Rect2(0.5, 7.5, 9, 0.5), Rect2(0, 0, 0.5, 8),
			Rect2(9.5, 1, 0.5, 3)]
	var plan: EdgeFogPlan.Plan = EdgeFogPlan.plan(walls, _floors, 1.0, 0.2)
	var sides: Array[EdgeFogPlan.Place] = []
	for patch: EdgeFogPlan.Patch in plan.patches:
		sides.append(patch.side)
	assert_eq(sides, [EdgeFogPlan.Place.FAR, EdgeFogPlan.Place.NEAR, EdgeFogPlan.Place.SIDE, EdgeFogPlan.Place.SIDE]
			as Array[EdgeFogPlan.Place])
	assert_almost_eq(plan.patches[0].cover.end.y, 1.5, 0.001)
	assert_almost_eq(plan.patches[2].cover.end.x, 0.7, 0.001, "the reach of the sides")


func test_the_fog_of_the_sides_comes_down_to_the_near_corners() -> void:
	# A near wall over the whole width, and a corner post.
	var walls: Array[Rect2] = [Rect2(0, 7.5, 10, 0.5)]
	var ends: Array[Rect2] = []
	for patch: EdgeFogPlan.Patch in EdgeFogPlan.plan(walls, _floors, 1.0).patches:
		if patch.side == EdgeFogPlan.Place.SIDE:
			ends.append(patch.core)
			assert_between(patch.cover.end.y, 8.001, 8.1, "just over the border")
	assert_eq(ends, [Rect2(0, 7.5, 0.5, 0.5), Rect2(9.5, 7.5, 0.5, 0.5)] as Array[Rect2])
	var post: Array[Rect2] = [Rect2(0, 7.5, 0.5, 0.5)]
	assert_eq(EdgeFogPlan.plan(post, _floors, 1.0).patches[0].side, EdgeFogPlan.Place.SIDE)
	# A side wall that stands out past the near border does not take the fog with it.
	var long: Array[Rect2] = [Rect2(0, 2, 0.5, 6.5)]
	assert_between(EdgeFogPlan.plan(long, _floors, 1.0).patches[0].cover.end.y, 8.001, 8.1)
