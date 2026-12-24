extends GutTest
## FightCameraRig over a real FollowCamera in the tree, and the billboard's back view, yaw and hop-in.

var _cam: FollowCamera
var _rig: FightCameraRig
var _settings: FightCameraSettings


func before_each() -> void:
	_settings = FightCameraSettings.new()
	_settings.side_offset = 1.0
	_cam = FollowCamera.new()
	add_child_autofree(_cam)
	_cam.current = true
	_rig = FightCameraRig.new(_cam, _settings)


func _points() -> Array[Vector3]:
	var pts: Array[Vector3] = [Vector3(0, 0, 3), Vector3(0, 1.2, 3), Vector3(3, 0, -2), Vector3(3, 1.2, -2)]
	return pts


func test_go_home_is_immediate_and_still() -> void:
	await _rig.go_home(_points(), false, 0.0)
	var pose: FightCameraPose = _rig.home_pose(_points(), false)
	assert_true(_cam.global_position.is_equal_approx(pose.position))
	assert_almost_eq(_cam.rotation.x, -deg_to_rad(_settings.home_pitch_degrees), 0.0001)
	assert_lt(absf(_cam.rotation.x), absf(_cam.get_settings().view_rotation().x), "flatter than the follow view")
	assert_almost_eq(_cam.fov, _settings.home_fov, 0.0001)
	assert_false(_cam.is_following())
	assert_true(_rig.is_active())
	var at: Vector3 = _cam.global_position
	for i: int in 5:
		await get_tree().process_frame
	assert_true(_cam.global_position.is_equal_approx(at), "nothing moves it afterwards")


func test_release_gives_the_follow_lens_back() -> void:
	await _rig.go_home(_points(), false, 0.0)
	await _rig.release(0.0)
	assert_true(_cam.lens_is_follow())
	assert_true(_cam.is_following())
	assert_false(_rig.is_active())


func test_snap_and_reset_restore_the_lens_mid_state() -> void:
	await _rig.go_home(_points(), false, 0.0)
	_cam.snap()
	assert_true(_cam.lens_is_follow())
	assert_true(_cam.is_following())
	await _rig.go_home(_points(), false, 0.0)
	_rig.reset()
	assert_true(_cam.lens_is_follow())
	assert_false(_rig.is_active())
	_rig.reset()
	assert_true(_cam.lens_is_follow(), "idempotent")


func test_mirrored_flips_the_side_shift() -> void:
	var plain: FightCameraPose = _rig.home_pose(_points(), false)
	_settings.side_offset = 0.0
	var centre: FightCameraPose = _rig.home_pose(_points(), false)
	_settings.side_offset = 1.0
	var mirrored: FightCameraPose = _rig.home_pose(_points(), true)
	assert_almost_eq(plain.position.x - centre.position.x, 1.0, 0.001)
	assert_almost_eq(mirrored.position.x - centre.position.x, -1.0, 0.001)


func test_a_timed_glide_ends_on_the_pose() -> void:
	await _rig.go_home(_points(), false, 0.05)
	assert_true(_cam.global_position.is_equal_approx(_rig.home_pose(_points(), false).position))
	assert_almost_eq(_cam.fov, _settings.home_fov, 0.0001)


func _billboard() -> PlaceholderBillboard:
	var b := PlaceholderBillboard.new()
	b.hop_settings = _settings
	add_child_autofree(b)
	return b


func test_billboard_follows_the_camera_yaw() -> void:
	_cam.rotation = Vector3(-0.6, deg_to_rad(10.0), 0.0)
	var b: PlaceholderBillboard = _billboard()
	b._orient()
	var yaw: float = b._face.global_basis.orthonormalized().get_euler(EULER_ORDER_YXZ).y
	assert_almost_eq(yaw, deg_to_rad(10.0), 0.01)


func test_facing_away_changes_the_painted_block() -> void:
	var b: PlaceholderBillboard = _billboard()
	var with_eyes: int = hash(b._sprite.texture.get_image().get_data())
	b.facing_away = true
	var without: int = hash(b._sprite.texture.get_image().get_data())
	assert_ne(with_eyes, without)


func test_hop_to_lands_on_the_target_and_lunge_works_after() -> void:
	var b: PlaceholderBillboard = _billboard()
	b.play_hop_to(Vector3(2, 0, -1), 0.0)
	assert_true(b.global_position.is_equal_approx(Vector3(2, 0, -1)))
	b.play_hop_to(Vector3(-3, 0, 4), 0.15)
	assert_true(b.is_hopping())
	await get_tree().create_timer(0.4).timeout
	assert_false(b.is_hopping())
	assert_true(b.global_position.is_equal_approx(Vector3(-3, 0, 4)))
	assert_eq(b._face.position, Vector3.ZERO)
	b.play_lunge(Vector3(0, 0, 0), 0.1)
	await get_tree().create_timer(0.3).timeout
	assert_eq(b._face.position, Vector3.ZERO, "the lunge came back")


func test_settle_hop_cuts_a_hop_short_onto_the_target() -> void:
	var b: PlaceholderBillboard = _billboard()
	b.play_hop_to(Vector3(4, 0, 3), 2.0)
	await get_tree().create_timer(0.1).timeout
	assert_true(b.is_hopping())
	b.settle_hop()
	assert_false(b.is_hopping())
	assert_true(b.global_position.is_equal_approx(Vector3(4, 0, 3)))


func test_hop_moves_a_separate_mover() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	var b := PlaceholderBillboard.new()
	b.hop_settings = _settings
	body.add_child(b)
	b.play_hop_to(Vector3(1, 0, 2), 0.0, body)
	assert_true(body.global_position.is_equal_approx(Vector3(1, 0, 2)))


func test_side_shift_keeps_the_group_inside_the_frame() -> void:
	var pose: FightCameraPose = _rig.home_pose(_points(), false)
	var size: Vector2 = _cam.get_viewport().get_visible_rect().size
	var rect: Rect2 = _cam.get_settings().frame_rect
	for p: Vector3 in _points():
		var px: Vector2 = _rig.screen_point(pose, p)
		assert_true(px.is_finite())
		assert_gte(px.x / size.x, rect.position.x - 0.01)
		assert_lte(px.x / size.x, rect.end.x + 0.01)
		assert_gte(px.y / size.y, rect.position.y - 0.01)
		assert_lte(px.y / size.y, rect.end.y + 0.01)


#region Enemy-turn shots
func _party() -> Array[Vector3]:
	var pts: Array[Vector3] = [Vector3(-0.6, 0, 3), Vector3(-0.6, 1.2, 3), Vector3(0.6, 0, 3), Vector3(0.6, 1.0, 3)]
	return pts


func test_push_in_moves_and_ease_home_restores_the_stored_home() -> void:
	await _rig.go_home(_points(), false, 0.0)
	var home: Vector3 = _cam.global_position
	_rig.push_in(Vector3(3, 0.6, -2), 1.0, 0.0, _party())
	assert_false(_cam.global_position.is_equal_approx(home), "pushed in")
	assert_false(_rig.is_at_home())
	_rig.ease_home(0.0)
	assert_true(_cam.global_position.is_equal_approx(home))
	assert_true(_rig.is_at_home())


func test_worst_case_push_in_keeps_the_party_in_the_frame() -> void:
	var enemies: Array[Vector3] = [Vector3(-4, 0, -4), Vector3(-2, 0, -4), Vector3(2, 0, -2), Vector3(4, 0, -2)]
	var pts: Array[Vector3] = _party()
	for e: Vector3 in enemies:
		pts.append(e)
		pts.append(e + Vector3(0, 1.2, 0))
	await _rig.go_home(pts, true, 0.0)
	var size: Vector2 = _cam.get_viewport().get_visible_rect().size
	var margin: float = _settings.push_in_edge_margin
	for e: Vector3 in enemies:
		_rig.push_in(e + Vector3(0, 0.6, 0), 1.0, 0.0, _party())
		var pose := FightCameraPose.new()
		pose.position = _cam.global_position
		pose.rotation = _cam.rotation
		pose.fov = _cam.fov
		for p: Vector3 in _party():
			var at: Vector2 = _rig.screen_point(pose, p)
			assert_true(is_finite(at.x), "in front of the lens")
			assert_between(at.x, size.x * margin - 1.0, size.x * (1.0 - margin) + 1.0, "x inside the margin")
			assert_between(at.y, size.y * margin - 1.0, size.y * (1.0 - margin) + 1.0, "y inside the margin")
		_rig.ease_home(0.0)


func test_kick_ends_at_zero_and_reset_or_release_clears_one_in_flight() -> void:
	await _rig.go_home(_points(), false, 0.0)
	_rig.kick(0.1, 0.05)
	await get_tree().create_timer(0.2).timeout
	assert_eq(_cam.h_offset, 0.0)
	assert_eq(_cam.v_offset, 0.0)
	_rig.kick(0.1, 5.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_ne(_cam.v_offset, 0.0, "shaking")
	_rig.reset()
	assert_eq(_cam.v_offset, 0.0)
	assert_eq(_cam.h_offset, 0.0)
	await _rig.go_home(_points(), false, 0.0)
	_rig.kick(0.1, 5.0)
	await get_tree().process_frame
	await _rig.release(0.0)
	assert_eq(_cam.v_offset, 0.0)


func test_shop_front_pose_is_exact_after_a_kick_and_reset() -> void:
	var before: Dictionary = _cam.get_pose()
	_rig.kick(0.1, 5.0)
	await get_tree().process_frame
	_rig.reset()
	assert_eq(_cam.h_offset, 0.0)
	assert_eq(_cam.v_offset, 0.0)
	assert_true((before.rotation as Vector3).is_equal_approx(_cam.rotation))
	assert_almost_eq(float(before.fov), _cam.fov, 0.00001)


func test_push_in_and_ease_home_do_nothing_after_release() -> void:
	await _rig.go_home(_points(), false, 0.0)
	await _rig.release(0.0)
	var at: Vector3 = _cam.global_position
	_rig.push_in(Vector3(3, 0.6, -2), 1.0, 0.0, _party())
	assert_true(_rig.ease_home(0.1) == null)
	assert_true(_cam.global_position.is_equal_approx(at))
#endregion


#region Re-frame on spawn and death (every living enemy stays on screen)
func _assert_in_frame(pose: FightCameraPose, points: Array[Vector3], label: String) -> void:
	var size: Vector2 = _cam.get_viewport().get_visible_rect().size
	var rect: Rect2 = _cam.get_settings().frame_rect
	for p: Vector3 in points:
		var px: Vector2 = _rig.screen_point(pose, p)
		assert_true(px.is_finite(), label)
		assert_true(rect.grow(0.01).has_point(px / size), "%s: %s at %s is inside the play area" % [label, p, px / size])


func test_a_far_spawn_pulls_back_and_a_death_comes_back_in() -> void:
	await _rig.go_home(_points(), false, 0.0)
	var before: float = _rig.get_home().distance
	var grown: Array[Vector3] = _points()
	grown.append_array([Vector3(9, 0, -6), Vector3(9, 1.2, -6)] as Array[Vector3])
	var kept: Array[Vector3] = grown.duplicate()
	_rig.ease_home(0.0, grown, false)
	assert_eq(grown, kept, "the re-frame never moves a point")
	assert_gt(_rig.get_home().distance, before, "the camera pulls back")
	assert_true(_rig.get_home().fits)
	assert_true(_rig.is_at_home())
	_assert_in_frame(_rig.get_home(), grown, "after the spawn")
	_rig.ease_home(0.0, _points(), false)
	assert_almost_eq(_rig.get_home().distance, before, 0.01, "after the death the camera comes back in")


func test_the_flat_row_reframes_with_the_follow_lens() -> void:
	await _rig.go_flat(_points(), 0.0)
	assert_true(_rig.is_active())
	assert_true(_rig.is_flat())
	assert_true(_cam.lens_is_follow(), "the flat row keeps the follow tilt and field of view")
	assert_true(_cam.global_position.is_equal_approx(_cam.framing_position(_points())), "the same framing as the old flat row")
	var before: float = _rig.get_home().distance
	var grown: Array[Vector3] = _points()
	grown.append_array([Vector3(-9, 0, -6), Vector3(-9, 1.2, -6)] as Array[Vector3])
	_rig.ease_home(0.0, grown, false)
	assert_true(_cam.lens_is_follow())
	assert_gt(_rig.get_home().distance, before)
	_rig.ease_home(0.0, _points(), false)
	assert_almost_eq(_rig.get_home().distance, before, 0.01)
	await _rig.release(0.0)
	assert_false(_rig.is_flat())
	assert_true(_cam.is_following())


func test_a_group_too_wide_for_the_farthest_distance_does_not_fit() -> void:
	_settings.max_distance = 6.0
	var wide: Array[Vector3] = _points()
	wide.append_array([Vector3(60, 0, -6), Vector3(-60, 0, -6)] as Array[Vector3])
	var pose: FightCameraPose = _rig.home_pose(wide, false)
	assert_false(pose.fits, "past the safety net the fit fails (and go_home / ease_home warn)")
	assert_almost_eq(pose.distance, 6.0, 0.01)
#endregion
