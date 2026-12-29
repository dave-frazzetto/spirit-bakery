extends GutTest
## Solid cosmetic props (SolidPropCheck): one that would close a way or stand too near something is left out, the rest and
## every walk-through prop stay, the plan is not touched. In-memory sections and props only.

const SLOT := Vector2i(0, 0)


func _prop(foot: Vector2) -> CosmeticProp:
	var prop := CosmeticProp.new()
	prop.id = &"p"
	prop.foot = foot
	return prop


## A 6 m wide way of 20 m from the spawn (west) to a gathering spot by the east end.
func _way() -> RoomPlan:
	var info: SectionInfo = SectionKit.make("way", ["entry"] as Array[String], Vector2(20, 6))
	info.spots.append(SectionKit.slot(8, 0, false, true))
	var placed := RoomPlan.Placed.new()
	placed.info = info
	var plan := RoomPlan.new()
	plan.placed.append(placed)
	plan.spawn = Vector2(-8, 0)
	plan.kept_spots[Vector2i(0, 0)] = true
	# A spot near the spawn, which every room needs.
	info.spots.append(SectionKit.slot(-6, 2, false, true))
	plan.kept_spots[Vector2i(0, 1)] = true
	return plan


func _prune(plan: RoomPlan, prop: CosmeticProp, at: Array[Vector2]) -> Array[Vector2i]:
	var picks: Dictionary[Vector2i, CosmeticPicker.Pick] = {}
	for pos: Vector2 in at:
		var slot := SectionInfo.CosmeticSlotInfo.new()
		slot.pos = pos
		var pick := CosmeticPicker.Pick.new()
		pick.prop = prop
		picks[Vector2i(0, plan.placed[0].info.cosmetics.size())] = pick
		plan.placed[0].info.cosmetics.append(slot)
	return SolidPropCheck.prune(plan, picks, CosmeticPropLibrary.new()).keys()


func test_a_small_box_in_the_open_stays() -> void:
	assert_eq(_prune(_way(), _prop(Vector2(0.4, 0.3)), [Vector2(0, 2)] as Array[Vector2]), [SLOT] as Array[Vector2i])


func test_a_box_that_closes_or_badly_narrows_the_way_is_left_out() -> void:
	assert_eq(_prune(_way(), _prop(Vector2(0.5, 6)), [Vector2.ZERO] as Array[Vector2]), [] as Array[Vector2i], "closed")
	assert_eq(_prune(_way(), _prop(Vector2(0.5, 5)), [Vector2.ZERO] as Array[Vector2]), [] as Array[Vector2i], "half a metre left")


func test_of_two_that_close_the_way_together_one_stays() -> void:
	var kept: Array[Vector2i] = _prune(_way(), _prop(Vector2(0.5, 3)), [Vector2(0, -1.5), Vector2(0, 1.5)] as Array[Vector2])
	assert_eq(kept, [SLOT] as Array[Vector2i])


func test_a_walk_through_prop_may_stand_anywhere() -> void:
	assert_eq(_prune(_way(), _prop(Vector2.ZERO), [Vector2(8, 0)] as Array[Vector2]), [SLOT] as Array[Vector2i])


func test_a_box_a_little_too_near_is_moved_aside_and_one_much_too_near_is_left_out() -> void:
	var foot := Vector2(0.4, 0.3)
	assert_eq(_prune(_way(), _prop(foot), [Vector2(7, 0)] as Array[Vector2]), [SLOT] as Array[Vector2i], "beside a spot")
	assert_eq(_prune(_way(), _prop(foot), [Vector2(8, 0)] as Array[Vector2]), [] as Array[Vector2i], "on the spot")


func test_a_box_keeps_clear_of_what_matters() -> void:
	var library := CosmeticPropLibrary.new()
	var plan: RoomPlan = _way()
	var info: SectionInfo = plan.placed[0].info
	var door := SectionInfo.Door.new()
	door.pos = Vector2(4, -3)
	door.front = Vector2(4, -1.2)
	info.doors.append(door)
	var enemy: SectionInfo.Slot = SectionKit.slot(0, 0)
	enemy.body = Vector2(5, 1)
	info.optionals.append(enemy)
	var small := Vector2(0.2, 0.2)
	assert_false(SolidPropCheck.is_clear(plan, Rect2(Vector2(8.3, 0), small), library), "a gathering spot")
	assert_false(SolidPropCheck.is_clear(plan, Rect2(Vector2(-8.3, 0), small), library), "the spawn")
	assert_false(SolidPropCheck.is_clear(plan, Rect2(Vector2(4.5, -2), small), library), "a gate")
	assert_true(SolidPropCheck.is_clear(plan, Rect2(Vector2(2, 0), small), library), "an enemy that is not there")
	plan.optional_picks[Vector2i(0, 0)] = EncounterData.new()
	assert_false(SolidPropCheck.is_clear(plan, Rect2(Vector2(2, 0), small), library), "the end of a wide enemy")
	assert_true(SolidPropCheck.is_clear(plan, Rect2(Vector2(-4, -2), small), library), "clear of all of them")


func test_a_box_stands_under_the_foot_of_the_drawing() -> void:
	var prop: CosmeticProp = _prop(Vector2(0.2, 0.4))
	prop.foot_offset = -0.5
	assert_true(prop.foot_box(Vector2(1, 2)).is_equal_approx(Rect2(0.4, 1.8, 0.2, 0.4)))


func test_whoever_stands_in_a_box_is_moved_to_the_nearest_free_ground() -> void:
	var boxes: Array[Rect2] = [Rect2(-0.5, -0.2, 1, 0.4)]
	var floors: Array[Rect2] = [Rect2(-5, -5, 10, 10)]
	var none: Array[Rect2] = []
	var out: Vector2 = FootPush.out(Vector2(0, 0.1), 0.35, boxes, none, floors)
	assert_almost_eq(out.y, 0.55, 0.06, "out by the nearest side")
	assert_eq(FootPush.out(Vector2(3, 0), 0.35, boxes, none, floors), Vector2(3, 0), "one standing clear stays")
	var wall: Array[Rect2] = [Rect2(-5, 0.6, 10, 0.5)]
	out = FootPush.out(Vector2(0, 0.1), 0.35, boxes, wall, floors)
	assert_lt(out.y, -0.5, "never into the wall behind it")
	out = FootPush.out(Vector2(0, 0.1), 0.35, boxes, none, [Rect2(-5, -5, 10, 5.3)] as Array[Rect2])
	assert_lt(out.y, -0.5, "nor off the ground")
