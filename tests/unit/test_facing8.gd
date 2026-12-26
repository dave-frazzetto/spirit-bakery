extends GutTest
## Rules of the eight-direction facing.


func test_nearest_of_eight_on_the_ground_plane() -> void:
	var cases: Dictionary = {
		Vector2(0, 1): Facing8.Dir.FRONT, Vector2(1, 1): Facing8.Dir.FRONT_RIGHT, Vector2(1, 0): Facing8.Dir.RIGHT,
		Vector2(1, -1): Facing8.Dir.BACK_RIGHT, Vector2(0, -1): Facing8.Dir.BACK, Vector2(-1, -1): Facing8.Dir.BACK_LEFT,
		Vector2(-1, 0): Facing8.Dir.LEFT, Vector2(-1, 1): Facing8.Dir.FRONT_LEFT,
	}
	for vector: Vector2 in cases:
		assert_eq(Facing8.from_vector(vector, Facing8.Dir.FRONT), cases[vector], str(vector))


func test_a_zero_vector_keeps_the_facing() -> void:
	assert_eq(Facing8.from_vector(Vector2.ZERO, Facing8.Dir.LEFT, 5.0), Facing8.Dir.LEFT)


func test_stickiness_holds_the_current_direction_past_the_border() -> void:
	# 27 degrees from the front towards the right: past the 22.5 degree border.
	var vector := Vector2(sin(deg_to_rad(27.0)), cos(deg_to_rad(27.0)))
	assert_eq(Facing8.from_vector(vector, Facing8.Dir.FRONT), Facing8.Dir.FRONT_RIGHT)
	assert_eq(Facing8.from_vector(vector, Facing8.Dir.FRONT, 8.0), Facing8.Dir.FRONT)
	assert_eq(Facing8.from_vector(vector, Facing8.Dir.FRONT_RIGHT, 8.0), Facing8.Dir.FRONT_RIGHT)


func test_only_a_half_of_the_current_diagonal_is_a_release() -> void:
	assert_true(Facing8.is_diagonal_release(Facing8.Dir.BACK_RIGHT, Facing8.Dir.BACK))
	assert_true(Facing8.is_diagonal_release(Facing8.Dir.BACK_RIGHT, Facing8.Dir.RIGHT))
	assert_true(Facing8.is_diagonal_release(Facing8.Dir.FRONT_LEFT, Facing8.Dir.FRONT))
	assert_false(Facing8.is_diagonal_release(Facing8.Dir.BACK_RIGHT, Facing8.Dir.LEFT))
	assert_false(Facing8.is_diagonal_release(Facing8.Dir.BACK_RIGHT, Facing8.Dir.BACK_LEFT))
	assert_false(Facing8.is_diagonal_release(Facing8.Dir.RIGHT, Facing8.Dir.BACK_RIGHT))


func test_left_directions_mirror_the_right_drawings() -> void:
	var pairs: Array = [[Facing8.Dir.LEFT, Facing8.Dir.RIGHT], [Facing8.Dir.FRONT_LEFT, Facing8.Dir.FRONT_RIGHT],
			[Facing8.Dir.BACK_LEFT, Facing8.Dir.BACK_RIGHT]]
	for pair: Array in pairs:
		assert_eq(Facing8.drawn_name(pair[0]), Facing8.drawn_name(pair[1]))
		assert_true(Facing8.is_mirrored(pair[0]))
		assert_false(Facing8.is_mirrored(pair[1]))
	for straight: Facing8.Dir in [Facing8.Dir.FRONT, Facing8.Dir.BACK]:
		assert_false(Facing8.is_mirrored(straight))
	assert_eq(Facing8.animation_name(Facing8.ANIM_WALK, Facing8.Dir.BACK_LEFT), &"walk_back_side")
