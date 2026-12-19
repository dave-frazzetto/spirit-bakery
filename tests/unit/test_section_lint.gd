extends GutTest
## The section authoring rules (SectionLint) on hand-built sections.


func _walls_around(info: SectionInfo, gaps: Array[Rect2] = []) -> void:
	var r: Rect2 = info.floors[0]
	var t: float = 0.5
	info.walls.append(Rect2(r.position, Vector2(r.size.x, t)))
	info.walls.append(Rect2(r.position + Vector2(0, r.size.y - t), Vector2(r.size.x, t)))
	info.walls.append(Rect2(r.position, Vector2(t, r.size.y)))
	info.walls.append(Rect2(r.position + Vector2(r.size.x - t, 0), Vector2(t, r.size.y)))


func _corridor() -> SectionInfo:
	var info: SectionInfo = SectionKit.make("c", ["corridor"] as Array[String], Vector2(12, 6),
			[[SectionInfo.Dir.WEST, 0], [SectionInfo.Dir.EAST, 0]])
	# Walls on the long sides only; the short ends are the sockets.
	info.walls.append(Rect2(-6, -3, 12, 0.5))
	info.walls.append(Rect2(-6, 2.5, 12, 0.5))
	return info


func test_a_clean_corridor_passes() -> void:
	assert_eq(SectionLint.check(_corridor()).size(), 0, "no problems")


func test_a_section_needs_ground_and_a_role() -> void:
	assert_gt(SectionLint.check(SectionInfo.new()).size(), 0, "no ground")
	var bare: SectionInfo = SectionKit.make("x", [] as Array[String], Vector2(6, 6))
	assert_true("no role in the SectionData" in SectionLint.check(bare), "no role")


func test_an_open_boundary_is_a_leak() -> void:
	var info: SectionInfo = _corridor()
	info.walls.pop_back()
	var problems: PackedStringArray = SectionLint.check(info)
	assert_gt(problems.size(), 0, "a missing wall is reported")
	assert_true(problems[0].begins_with("the boundary is open"), "as an open boundary")


func test_off_grid_and_bad_sockets_are_reported() -> void:
	var odd: SectionInfo = SectionKit.make("odd", ["chamber"] as Array[String], Vector2(7, 6), [[SectionInfo.Dir.EAST, 0]])
	assert_gt(SectionLint.check(odd).size(), 0, "a 7 m wide ground is off the 1 m grid")
	var wide: SectionInfo = _corridor()
	wide.sockets[0].width = 5
	assert_gt(SectionLint.check(wide).size(), 0, "a socket of width 5 is not allowed")
	var inside: SectionInfo = _corridor()
	inside.sockets[0].pos = Vector2(-3, 0)
	assert_gt(SectionLint.check(inside).size(), 0, "a socket away from the boundary is reported")


func test_a_wall_that_closes_the_way_is_reported() -> void:
	var info: SectionInfo = _corridor()
	info.walls.append(Rect2(-0.5, -3, 1, 6))
	var problems: PackedStringArray = SectionLint.check(info)
	assert_gt(problems.size(), 0, "a wall across the corridor")
	assert_true("cannot be reached" in problems[0], "the sockets are not joined inside the section")


func test_role_rules() -> void:
	var door: SectionInfo = SectionKit.door_bay("d", SectionInfo.Dir.SOUTH)
	assert_true("a door section has exactly one ExitDoor (has 1)" not in SectionLint.check(door), "a door bay has its door")
	door.doors.clear()
	assert_true("a door section has exactly one ExitDoor (has 0)" in SectionLint.check(door), "a door bay without a door")
	var feature: SectionInfo = SectionKit.feature_chamber("f", SectionInfo.Dir.SOUTH)
	feature.has_feature = false
	assert_true("a feature section (and only it) has the FeatureSpot" in SectionLint.check(feature), "no FeatureSpot")
	var entry: SectionInfo = SectionKit.make("e", ["entry"] as Array[String], Vector2(10, 10), [[SectionInfo.Dir.EAST, 0]])
	var problems: PackedStringArray = SectionLint.check(entry)
	assert_true("an entry section needs a Spawn marker" in problems, "an entry needs its Spawn")
