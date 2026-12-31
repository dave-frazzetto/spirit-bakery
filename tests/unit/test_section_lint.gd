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


func test_a_shop_chamber_needs_its_square_of_four_columns() -> void:
	var shop: SectionInfo = SectionKit.make("s", ["feature"] as Array[String], Vector2(14, 14), [[SectionInfo.Dir.SOUTH, 0]])
	shop.has_feature = true
	for x: float in [-3.0, 3.0]:
		for z: float in [-3.0, 3.0]:
			shop.walls.append(Rect2(Vector2(x, z) - Vector2.ONE * 0.75, Vector2.ONE * 1.5))
	shop.feature = Vector2(1, 0)
	assert_false(_mentions(SectionLint.check(shop), "four giant columns"), "an ordinary feature chamber has no such rule")
	shop.tags = ["shop"]
	assert_true(_mentions(SectionLint.check(shop), "four giant columns"), "he does not stand in the middle")
	shop.feature = Vector2.ZERO
	assert_false(_mentions(SectionLint.check(shop), "four giant columns"), "in the middle of the four")
	var last: Rect2 = shop.walls.pop_back()
	assert_true(_mentions(SectionLint.check(shop), "four giant columns"), "one column is missing")
	shop.walls.append(last.grow(0.5))
	assert_true(_mentions(SectionLint.check(shop), "four giant columns"), "a wide column")


func test_a_door_anywhere_but_on_the_far_wall_is_reported() -> void:
	for socket_dir: int in [SectionInfo.Dir.SOUTH, SectionInfo.Dir.WEST, SectionInfo.Dir.EAST]:
		var good: PackedStringArray = SectionLint.check(SectionKit.door_bay("d", socket_dir))
		assert_false(_mentions(good, "face the camera") or _mentions(good, "far (north) wall"), "entered from side %d: %s" % [socket_dir, good])
	for door_dir: int in [SectionInfo.Dir.EAST, SectionInfo.Dir.SOUTH, SectionInfo.Dir.WEST]:
		var turned: SectionInfo = SectionKit.door_bay("d", SectionInfo.opposite(door_dir), door_dir)
		assert_true(_mentions(SectionLint.check(turned), "does not face the camera"), "a door on the wall of side %d" % door_dir)
	var inside: SectionInfo = SectionKit.door_bay("d", SectionInfo.Dir.SOUTH)
	inside.doors[0].pos.y += 3.0
	inside.doors[0].front.y += 3.0
	assert_true(_mentions(SectionLint.check(inside), "floor behind it"), "a door in the middle of the room")


func _cosmetic(x: float, z: float, placement: int = CosmeticProp.Placement.FLOOR) -> SectionInfo.CosmeticSlotInfo:
	var slot := SectionInfo.CosmeticSlotInfo.new()
	slot.pos = Vector2(x, z)
	slot.placement = placement
	return slot


func test_cosmetic_slots_must_stay_clear() -> void:
	var info: SectionInfo = SectionKit.make("room", ["chamber"] as Array[String], Vector2(14, 12), [[SectionInfo.Dir.WEST, 0]])
	_walls_around(info)
	info.optionals.append(SectionKit.slot(2, 0))
	info.cosmetics.append(_cosmetic(4, -4.8, CosmeticProp.Placement.WALL))
	assert_eq(SectionLint.check(info).size(), 0, "a slot by the wall, away from everything, is fine")
	info.cosmetics.append(_cosmetic(2.5, 0.5))
	info.cosmetics.append(_cosmetic(-5.5, 0))
	info.cosmetics.append(_cosmetic(7, 0))
	info.cosmetics.append(_cosmetic(0.0, 0.0, CosmeticProp.Placement.WALL))
	var problems: String = " | ".join(SectionLint.check(info))
	assert_true("too close to something" in problems, "next to an enemy: " + problems)
	assert_true("in the way of the socket" in problems, "in the lane of a socket: " + problems)
	assert_true("not on the ground" in problems or "inside a wall" in problems, "outside the room: " + problems)
	assert_true("not near a wall" in problems, "a wall slot in the middle of the room: " + problems)


func test_too_many_cosmetic_slots_are_reported() -> void:
	var info: SectionInfo = SectionKit.make("room", ["chamber"] as Array[String], Vector2(30, 30), [[SectionInfo.Dir.WEST, 0]])
	_walls_around(info)
	for i: int in SectionLint.COSMETIC_MAX + 1:
		info.cosmetics.append(_cosmetic(-8.0 + float(i) * 2.0, 10.0))
	assert_true("cosmetic slots (at most" in " | ".join(SectionLint.check(info)), "reported")


func _hall() -> SectionInfo:
	var info: SectionInfo = SectionKit.boss_hall("hall", SectionInfo.Dir.SOUTH)
	# Walls inside the 10 x 10 ground; the south wall has the 6 m gap of the socket.
	info.walls.append(Rect2(-5, -5, 10, 0.5))
	info.walls.append(Rect2(-5, -5, 0.5, 10))
	info.walls.append(Rect2(4.5, -5, 0.5, 10))
	info.walls.append(Rect2(-5, 4.5, 2, 0.5))
	info.walls.append(Rect2(3, 4.5, 2, 0.5))
	info.boss_encounter.enemies.assign([EnemyData.new()])
	return info


func test_a_boss_section_holds_one_boss_with_its_fight_and_the_pentagram() -> void:
	assert_eq(SectionLint.check(_hall()).size(), 0, "a clean boss hall passes: %s" % [SectionLint.check(_hall())])
	var no_fight: SectionInfo = _hall()
	no_fight.boss_encounter = null
	assert_true(_mentions(SectionLint.check(no_fight), "no encounter"), "the boss needs its own fight")
	var no_pentagram: SectionInfo = _hall()
	no_pentagram.pentagrams = 0
	assert_true(_mentions(SectionLint.check(no_pentagram), "Pentagram"), "and the pentagram")
	var two: SectionInfo = _hall()
	two.bosses = 2
	assert_true(_mentions(SectionLint.check(two), "exactly one boss"), "and no second boss")


func test_a_boss_section_has_no_other_role_and_nothing_else_holds_a_boss() -> void:
	var mixed: SectionInfo = _hall()
	mixed.roles.append("chamber")
	assert_true(_mentions(SectionLint.check(mixed), "no other role"), "a second role would put the boss in other rooms")
	var stray: SectionInfo = _corridor()
	stray.bosses = 1
	assert_true(_mentions(SectionLint.check(stray), "only a boss section holds a boss"), "a boss in a corridor")
	var stray_pentagram: SectionInfo = _corridor()
	stray_pentagram.pentagrams = 1
	assert_true(_mentions(SectionLint.check(stray_pentagram), "only a boss section holds the pentagram"), "a pentagram in a corridor")


func _mentions(problems: PackedStringArray, text: String) -> bool:
	for problem: String in problems:
		if text in problem:
			return true
	return false


func _solid(box: Rect2) -> SectionInfo.Solid:
	var solid := SectionInfo.Solid.new()
	solid.box = box
	return solid


## Rule: decorations placed by hand leave a way of 2 m and keep off the boss and the pentagram.
func test_solid_decorations_leave_the_way_the_boss_and_the_pentagram_free() -> void:
	var info: SectionInfo = _corridor()
	info.solids.append(_solid(Rect2(-0.5, -2.5, 1, 0.8)))
	assert_eq(SectionLint.check(info).size(), 0, "one at the side is fine")
	info.solids.append(_solid(Rect2(-0.5, 0.0, 1, 0.8)))
	assert_eq(SectionLint.check(info).size(), 1, "two that leave only narrow gaps are reported")
	var hall: SectionInfo = SectionKit.boss_hall("b", SectionInfo.Dir.SOUTH)
	_walls_around(hall)
	hall.walls[1] = Rect2(-5, 4.5, 2, 0.5)
	hall.walls.append(Rect2(3, 4.5, 2, 0.5))
	hall.boss_encounter.enemies.append(EnemyData.new())
	assert_eq("; ".join(SectionLint.check(hall)), "", "the bare hall is fine")
	for at: Vector2 in [hall.boss, hall.pentagram]:
		hall.solids.assign([_solid(Rect2(at, Vector2(0.4, 0.4)))])
		assert_gt(SectionLint.check(hall).size(), 0, "a decoration at %s is reported" % at)
