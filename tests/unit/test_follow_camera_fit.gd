extends GutTest
## The pure framing maths of FollowCamera (fit_pose), on in-test numbers.

const ASPECT := 16.0 / 9.0
const RECT := Rect2(0.2, 0.2, 0.6, 0.6)
const LOOK_NORTH := Vector3.ZERO


func _pts(list: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector3 in list:
		out.append(p)
	return out


func test_fit_inside_the_rect_at_the_closest_distance() -> void:
	var points := _pts([Vector3(-2, 0, -10), Vector3(2, 0, -10)])
	var fit: Dictionary = FollowCamera.fit_pose(points, LOOK_NORTH, 40.0, ASPECT, RECT, 1.0, 40.0)
	assert_true(fit.fits)
	var tan_h: float = tan(deg_to_rad(40.0) * 0.5) * ASPECT
	assert_almost_eq(fit.distance as float, 2.0 / (RECT.size.x * tan_h), 0.01, "closest distance that fits")
	assert_almost_eq((fit.position as Vector3).x, 0.0, 0.001, "centred")


func test_frozen_single_point_fixture() -> void:
	# One point straight ahead needs no shift and fits at once: the camera stands min_d back.
	var fit: Dictionary = FollowCamera.fit_pose(_pts([Vector3(0, 0, -10)]), LOOK_NORTH, 45.0, ASPECT, Rect2(0.25, 0.25, 0.5, 0.5), 3.0, 30.0)
	assert_true(fit.fits)
	assert_eq(fit.distance, 3.0)
	assert_true((fit.position as Vector3).is_equal_approx(Vector3(0, 0, -7)), "got %s" % [fit.position])


func test_a_lower_pitch_frames_from_another_place() -> void:
	var points := _pts([Vector3(-2, 0, -10), Vector3(2, 2, -12)])
	var high: Dictionary = FollowCamera.fit_pose(points, Vector3(-deg_to_rad(36.0), 0, 0), 45.0, ASPECT, RECT, 2.0, 40.0)
	var low: Dictionary = FollowCamera.fit_pose(points, Vector3(-deg_to_rad(18.0), 0, 0), 45.0, ASPECT, RECT, 2.0, 40.0)
	assert_false((high.position as Vector3).is_equal_approx(low.position))
	assert_gt((high.position as Vector3).y, (low.position as Vector3).y, "the steeper view stands higher")


func test_points_behind_the_camera_do_not_fit() -> void:
	var fit: Dictionary = FollowCamera.fit_pose(_pts([Vector3(0, 0, 0), Vector3(0, 0, 50)]), LOOK_NORTH, 45.0, ASPECT, RECT, 1.0, 10.0)
	assert_false(fit.fits)


func test_instance_framing_position_is_fit_pose() -> void:
	var cam := FollowCamera.new()
	add_child_autofree(cam)
	var s: CameraSettings = cam.get_settings()
	var points := _pts([Vector3(-3, 0, -4), Vector3(4, 1.5, -9), Vector3(1, 0, -6)])
	var expected: Dictionary = FollowCamera.fit_pose(points, s.view_rotation(), cam.fov, cam._aspect(), s.frame_rect,
			s.frame_min_distance, s.frame_max_distance)
	assert_true(cam.framing_position(points).is_equal_approx(expected.position))
	var pose: Dictionary = cam.framing_pose(points, s.view_rotation(), cam.fov, s.frame_min_distance, s.frame_max_distance)
	assert_true((pose.position as Vector3).is_equal_approx(expected.position))


func test_exploring_stands_closer_in_touch_mode_and_aims_where_the_witch_walks() -> void:
	var s := CameraSettings.new()
	s.explore_distance = 12.0
	s.explore_touch_distance = 6.0
	var feet := Vector3(3, 0, -5)
	var aim: Vector3 = feet + s.explore_focus_offset
	assert_almost_eq(s.explore_position(feet, false).distance_to(aim), 12.0, 0.001)
	assert_almost_eq(s.explore_position(feet, true).distance_to(aim), 6.0, 0.001)
	assert_eq(s.look_ahead(0.0), 0.0, "standing still: no look ahead")
	assert_gt(s.look_ahead(4.0), 0.0, "walking down aims below her")
	assert_lt(s.look_ahead(-4.0), 0.0, "walking up aims above her")


func test_the_exploring_camera_leads_a_witch_walking_down_instead_of_trailing_her() -> void:
	var witch := CharacterBody3D.new()
	add_child_autofree(witch)
	var cam := FollowCamera.new()
	cam.settings = CameraSettings.new()
	cam.exploring = true
	add_child_autofree(cam)
	cam.set_process(false)
	cam.target = witch
	cam.snap()
	var standing: float = cam.global_position.z - witch.global_position.z
	witch.velocity = Vector3(0, 0, 5)
	for i: int in 180:
		witch.global_position += witch.velocity / 60.0
		cam._process(1.0 / 60.0)
	assert_gt(cam.global_position.z - witch.global_position.z, standing, "the view is moved down, ahead of her")
