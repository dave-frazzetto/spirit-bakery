extends GutTest
## Nearest-enemy aim (Trello "nearest-enemy aim"): the aiming card points at the enemy nearest the pointer, sticky
## so it does not flicker; the hand, the sequence column and the sacrifice box keep winning over it.


## Rule: the nearest finite point wins anywhere (gaps and overlaps alike); infinite points are no candidates.
func test_nearest_wins_and_skips_missing_enemies() -> void:
	var points: Array[Vector2] = [Vector2(100, 100), Vector2(300, 100), Vector2(500, 100)]
	assert_eq(AimPicker.pick(Vector2(190, 400), points), 0, "far below the row, still the nearest one")
	assert_eq(AimPicker.pick(Vector2(210, 100), points), 1, "just past the midpoint")
	points[1] = Vector2.INF
	assert_eq(AimPicker.pick(Vector2(300, 100), points), 0, "a dead / unaimable enemy is skipped (ties go to the first)")
	var none: Array[Vector2] = [Vector2.INF]
	assert_eq(AimPicker.pick(Vector2.ZERO, none), -1, "no candidate")
	assert_eq(AimPicker.pick(Vector2.ZERO, [] as Array[Vector2]), -1, "no enemy")


## Rule: the current pick holds until another is at least `stickiness` nearer, on both sides of the midpoint.
func test_stickiness_holds_near_the_midpoint_and_releases_past_it() -> void:
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(200, 0)]
	var s: float = 0.15
	# 0.15 nearer: the other must be at 85% of the current distance or less. From 0 at x: 200 - x <= 0.85 x.
	var threshold: float = 200.0 / 1.85
	assert_eq(AimPicker.pick(Vector2(threshold - 2.0, 0), points, 0, s), 0, "slightly nearer B, A holds")
	assert_eq(AimPicker.pick(Vector2(threshold + 2.0, 0), points, 0, s), 1, "clearly nearer B, B takes over")
	assert_eq(AimPicker.pick(Vector2(200.0 - threshold + 2.0, 0), points, 1, s), 1, "and back: B holds")
	assert_eq(AimPicker.pick(Vector2(200.0 - threshold - 2.0, 0), points, 1, s), 0, "clearly nearer A again")
	points[0] = Vector2.INF
	assert_eq(AimPicker.pick(Vector2(0, 0), points, 0, s), 1, "a current pick that died gives way")


## Rule: on touch the aim is measured above the finger.
func test_thumb_point_is_above_the_finger() -> void:
	assert_eq(AimPicker.thumb_point(Vector2(400, 700), 90.0), Vector2(400, 610))


## Rule: the hand (excluded) and fixed zones win over the resolver; the resolver wins over resolvable (enemy) rects
## and the fallback; without a resolver the rects decide as before.
func test_fixed_zones_and_the_hand_win_over_the_resolver() -> void:
	var drag := DragController.new()
	add_child_autofree(drag)
	var sequence: Control = _area(Rect2(0, 0, 100, 100))
	var enemy: Control = _area(Rect2(200, 0, 100, 100))
	var hand: Control = _area(Rect2(0, 500, 400, 100))
	drag.register_zone(&"sequence", sequence)
	drag.register_zone(&"aim_0", enemy, Vector4.ZERO, true)
	drag.exclude_area(hand)
	drag.fallback_zone = &"fallback"
	assert_eq(drag.zone_at(Vector2(250, 50)), &"aim_0", "no resolver: the enemy rect decides")
	drag.resolver = func(_p: Vector2) -> StringName: return &"aim_1"
	assert_eq(drag.zone_at(Vector2(50, 50)), &"sequence", "the sequence column wins")
	assert_eq(drag.zone_at(Vector2(100, 550)), &"", "the hand takes no drop")
	assert_eq(drag.zone_at(Vector2(250, 50)), &"aim_1", "the resolver wins over an enemy rect")
	assert_eq(drag.zone_at(Vector2(700, 300)), &"aim_1", "and over the fallback on empty battlefield")
	drag.resolver = func(_p: Vector2) -> StringName: return &""
	assert_eq(drag.zone_at(Vector2(700, 300)), &"fallback", "an empty answer leaves the rects and the fallback")


func _area(rect: Rect2) -> Control:
	var c := Control.new()
	c.position = rect.position
	c.size = rect.size
	add_child_autofree(c)
	return c
