extends GutTest
## ShopQueue: the shop front's pacing (PRD bakery-day-loop FR-10). Numbers come from the queue's own settings.


func test_first_customer_comes_at_once_then_one_per_interval() -> void:
	var q := ShopQueue.new(2.0, 3)
	assert_true(q.should_spawn(5, 0), "the first customer walks in at once")
	q.mark_spawned()
	q.tick(q.seconds_per_customer * 0.5)
	assert_false(q.should_spawn(4, 1), "not before the interval")
	q.tick(q.seconds_per_customer * 0.5)
	assert_true(q.should_spawn(4, 1))


func test_no_spawn_when_line_full_or_nobody_left() -> void:
	var q := ShopQueue.new(1.0, 2)
	assert_false(q.should_spawn(3, q.max_in_line), "the line is full")
	assert_false(q.should_spawn(0, 0), "nobody is left to come")


func test_fast_forward_speeds_up_then_finishes() -> void:
	var q := ShopQueue.new(2.0, 3)
	q.mark_spawned()
	assert_eq(q.advance_pace(), ShopQueue.Pace.FAST)
	q.tick(q.seconds_per_customer / q.fast_multiplier)
	assert_true(q.should_spawn(1, 0), "time runs fast_multiplier times faster")
	assert_eq(q.advance_pace(), ShopQueue.Pace.INSTANT)
	assert_false(q.should_spawn(1, 0), "instant serves everyone at once, nobody walks in")
	assert_eq(q.advance_pace(), ShopQueue.Pace.INSTANT, "stays instant")


func test_slots_line_up_from_the_counter() -> void:
	var counter := Vector3(1, 0, 2)
	var step := Vector3(0, 0, 1.5)
	assert_eq(ShopQueue.slot_position(counter, step, 0), counter)
	assert_eq(ShopQueue.slot_position(counter, step, 2), counter + step * 2)
