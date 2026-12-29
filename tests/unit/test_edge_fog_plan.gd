extends GutTest
## The edge fog's rules: inner walls left alone, and one unbroken field of distances round the fogged borders.

## A wide room with a narrower corridor running south out of it: the shape whose corners once cut the fog in pieces.
var _floors: Array[Rect2] = [Rect2(0, 0, 12, 6), Rect2(4, 6, 4, 8)]
var _fogged: Array[FloorEdgePlan.Edge] = [FloorEdgePlan.Edge.FAR, FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT]


func test_only_a_wall_with_floor_all_round_is_inner() -> void:
	var walls: Array[Rect2] = [Rect2(4, 3, 2, 2), Rect2(0, 2, 0.5, 4), Rect2(0, 0, 12, 0.5)]
	assert_eq(EdgeFogPlan.inner_walls(walls, _floors), PackedInt32Array([0]))


func test_the_field_holds_the_distance_to_the_nearest_fogged_border_and_to_the_floor() -> void:
	var borders: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(_floors, [], _fogged)
	var reach := 3.0
	var field: EdgeFogPlan.Field = EdgeFogPlan.field(borders, _floors, reach)
	assert_gt(field.rows * field.columns, 0)
	var wrong: int = 0
	for row: int in field.rows:
		for column: int in field.columns:
			var at: Vector2 = field.point(column, row)
			var near: float = reach
			for run: FloorEdgePlan.Run in borders:
				near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, run.point(run.from), run.point(run.to))))
			var off: float = EdgeFogPlan.TURN
			for rect: Rect2 in _floors:
				off = minf(off, at.distance_to(at.clamp(rect.position, rect.end)))
			var slot: int = row * field.columns + column
			if absf(field.to_border[slot] - near) > 0.001 or absf(field.off_floor[slot] - off) > 0.001:
				wrong += 1
	assert_eq(wrong, 0, "points with a wrong distance")


func test_the_field_covers_everything_in_reach_of_a_border() -> void:
	var borders: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(_floors, [], _fogged)
	var field: EdgeFogPlan.Field = EdgeFogPlan.field(borders, _floors, 3.0)
	for column: int in field.columns:
		for row: int in [0, field.rows - 1]:
			assert_almost_eq(field.to_border[row * field.columns + column], 3.0, 0.001, "no fog cut off at the field's own edge")


func test_no_borders_no_fog() -> void:
	var none: Array[FloorEdgePlan.Run] = []
	assert_eq(EdgeFogPlan.field(none, _floors, 3.0).to_border.size(), 0)
