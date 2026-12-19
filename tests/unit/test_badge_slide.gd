extends GutTest
## BadgeSlide / BadgeSlider: badges that overlap on screen slide apart. Pure numbers.

const SIZE := Vector2(200.0, 80.0)
const GAP := Vector2(12.0, 8.0)
const BOUNDS := Rect2(0, 0, 1920, 1080)


func _item(id: int, anchor: Vector2, below: bool = false, priority: int = -1) -> BadgeSlide.Item:
	return BadgeSlide.Item.make(id, anchor, SIZE, below, id if priority < 0 else priority)


func _resolve(items: Array[BadgeSlide.Item], max_shift: float = 260.0, bounds: Rect2 = BOUNDS) -> Dictionary[int, Vector2]:
	return BadgeSlide.resolve(items, bounds, GAP, max_shift)


func _rects(items: Array[BadgeSlide.Item], offsets: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for item: BadgeSlide.Item in items:
		var off: Vector2 = offsets.get(item.id, Vector2.ZERO)
		out.append(Rect2(BadgeSlide.rect_of(item.anchor, item.size, item.below).position + off, item.size))
	return out


func _overlap_count(rects: Array[Rect2]) -> int:
	var n: int = 0
	for i: int in rects.size():
		for j: int in range(i + 1, rects.size()):
			if rects[i].intersection(rects[j]).get_area() > 0.5:
				n += 1
	return n


func test_disjoint_badges_do_not_move() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(300, 500)), _item(1, Vector2(900, 500))]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_eq(r[0], Vector2.ZERO)
	assert_eq(r[1], Vector2.ZERO)


func test_two_on_one_anchor_moves_the_later_one_away() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500, 500))]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_eq(r[0], Vector2.ZERO)
	assert_almost_eq(r[1], Vector2(0.0, -(SIZE.y + GAP.y)), Vector2(0.01, 0.01))


func test_below_pair_moves_down() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500), true), _item(1, Vector2(500, 500), true)]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_almost_eq(r[1], Vector2(0.0, SIZE.y + GAP.y), Vector2(0.01, 0.01))


func test_far_enough_apart_in_one_column_are_untouched() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 700)), _item(1, Vector2(500, 700.0 - SIZE.y - GAP.y))]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_eq(r[1], Vector2.ZERO)


func test_three_stacked_end_apart() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 600)), _item(1, Vector2(510, 600)), _item(2, Vector2(520, 610))]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_eq(_overlap_count(_rects(items, r)), 0)


func test_horizontal_when_vertical_is_out_of_reach() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500, 500))]
	var r: Dictionary[int, Vector2] = _resolve(items, 260.0, Rect2(0, 400, 1920, 160))
	assert_ne(r[1].x, 0.0)
	assert_almost_eq(r[1].y, 0.0, 0.01)


func test_nothing_fits_gives_zero() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500, 500))]
	var r: Dictionary[int, Vector2] = _resolve(items, 10.0)
	assert_eq(r[1], Vector2.ZERO)


func test_non_finite_anchor_is_skipped() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2.INF), _item(1, Vector2(NAN, 3)), _item(2, Vector2(500, 500))]
	var r: Dictionary[int, Vector2] = _resolve(items)
	assert_false(r.has(0))
	assert_false(r.has(1))
	assert_eq(r[2], Vector2.ZERO)


func test_fuzz_is_deterministic_and_leaves_no_overlap_among_moved() -> void:
	for seed_value: int in 5:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + 1
		var items: Array[BadgeSlide.Item] = []
		for i: int in 5:
			items.append(_item(i, Vector2(rng.randf_range(400, 900), rng.randf_range(300, 700)), rng.randf() < 0.3))
		var a: Dictionary[int, Vector2] = _resolve(items)
		var b: Dictionary[int, Vector2] = _resolve(items)
		assert_eq(a, b)
		var rects: Array[Rect2] = _rects(items, a)
		for i: int in rects.size():
			for j: int in range(i + 1, rects.size()):
				if a[items[i].id] != Vector2.ZERO or a[items[j].id] != Vector2.ZERO:
					# A moved badge may only overlap if it had nowhere to go (then it stayed at zero).
					if a[items[j].id] != Vector2.ZERO and a[items[i].id] != Vector2.ZERO:
						assert_lt(rects[i].intersection(rects[j]).get_area(), 0.5, "seed %d pair %d,%d" % [seed_value, i, j])


func test_hysteresis_keeps_the_previous_direction() -> void:
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500, 500))]
	var first: Dictionary[int, Vector2] = _resolve(items)
	assert_eq(BadgeSlide.direction_of(first[1]), BadgeSlide.DIR_VERTICAL)
	# Make the sideways move look shorter: a near-complete overlap shifted so left would be shorter.
	items[1].anchor = Vector2(500 - 190, 500)
	var fresh: Dictionary[int, Vector2] = _resolve(items)
	var kept: Dictionary[int, Vector2] = BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {1: Vector2(0, -88)})
	assert_ne(BadgeSlide.direction_of(fresh[1]), BadgeSlide.DIR_VERTICAL, "without history the shorter sideways move wins")
	assert_eq(BadgeSlide.direction_of(kept[1]), BadgeSlide.DIR_VERTICAL)


func test_small_anchor_moves_change_the_offset_by_a_bounded_step() -> void:
	var slider := BadgeSlider.new()
	var last: Vector2 = Vector2.ZERO
	for frame: int in 40:
		var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500.0 + frame * 4.0, 500))]
		slider.update(items, BOUNDS, GAP, 260.0, 16.0, 1.0 / 60.0)
		var now: Vector2 = slider.offset_of(1)
		assert_lt(now.distance_to(last), 120.0, "frame %d" % frame)
		last = now


func test_resolve_uses_displayed_rects() -> void:
	# Badge 0 is still easing away from the spot where badge 1 sits; 1 must clear where 0 is shown now.
	var items: Array[BadgeSlide.Item] = [_item(0, Vector2(500, 500)), _item(1, Vector2(500, 420))]
	var r: Dictionary[int, Vector2] = BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {}, {0: Vector2(0, -80)})
	var rects: Array[Rect2] = _rects(items, {0: Vector2(0, -80), 1: r[1]})
	assert_lt(rects[0].intersection(rects[1]).get_area(), 0.5)


func test_ease_offset() -> void:
	var cur := Vector2(0, 0)
	var tgt := Vector2(0, -100)
	assert_eq(BadgeSlide.ease_offset(cur, tgt, 0.0, 16.0), cur)
	assert_eq(BadgeSlide.ease_offset(cur, tgt, -1.0, 16.0), cur)
	var prev_dist: float = cur.distance_to(tgt)
	for i: int in 200:
		cur = BadgeSlide.ease_offset(cur, tgt, 1.0 / 60.0, 16.0)
		var d: float = cur.distance_to(tgt)
		assert_true(d <= prev_dist)
		prev_dist = d
	assert_eq(cur, tgt)
	assert_eq(BadgeSlide.ease_offset(Vector2(0, -99.7), tgt, 0.001, 16.0), tgt)


func test_a_foot_badge_slides_clear_of_another_actor_but_not_of_its_own() -> void:
	# The badge hangs from (500, 400); an actor of ANOTHER owner stands under it, its own actor does not count.
	var badge := BadgeSlide.Item.make(1, Vector2(500, 400), SIZE, true, 1, 7, BadgeSlide.Avoid.ACTORS)
	var other := BadgeSlide.Solid.make(8, Rect2(450, 420, 100, 120), false)
	var own := BadgeSlide.Solid.make(7, Rect2(450, 420, 100, 120), false)
	var items: Array[BadgeSlide.Item] = [badge]
	var blocked: Dictionary[int, Vector2] = BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {}, {}, [other] as Array[BadgeSlide.Solid])
	assert_ne(blocked[1], Vector2.ZERO, "it moves off the other actor")
	var moved := Rect2(BadgeSlide.rect_of(badge.anchor, badge.size, true).position + blocked[1], SIZE)
	assert_false(moved.intersects(other.rect), "and clears it")
	var free: Dictionary[int, Vector2] = BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {}, {}, [own] as Array[BadgeSlide.Solid])
	assert_eq(free[1], Vector2.ZERO, "its own actor never pushes it")


func test_party_only_badges_ignore_enemy_actors() -> void:
	var badge := BadgeSlide.Item.make(1, Vector2(500, 400), SIZE, false, 1, 7, BadgeSlide.Avoid.PARTY)
	var enemy := BadgeSlide.Solid.make(8, Rect2(450, 330, 100, 100), false)
	var witch := BadgeSlide.Solid.make(-1, Rect2(450, 330, 100, 100), true)
	var items: Array[BadgeSlide.Item] = [badge]
	assert_eq(BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {}, {}, [enemy] as Array[BadgeSlide.Solid])[1], Vector2.ZERO)
	assert_ne(BadgeSlide.resolve(items, BOUNDS, GAP, 260.0, {}, {}, [witch] as Array[BadgeSlide.Solid])[1], Vector2.ZERO)
