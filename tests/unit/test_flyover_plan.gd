extends GutTest
## When a huge creature flies past (FlyoverPlan.tick) and which open air it takes (FlyoverPlan.open_lane). Fixtures only.

const STEP := 0.5


func _plan(average: float, spread: float) -> FlyoverPlan:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var plan := FlyoverPlan.new(rng)
	plan.average = average
	plan.spread = spread
	return plan


func test_gaps_are_random_within_the_spread_and_keep_the_average() -> void:
	var plan: FlyoverPlan = _plan(20.0, 0.5)
	var gaps: Array[float] = []
	var since: float = 0.0
	while gaps.size() < 400:
		since += STEP
		if plan.tick(STEP, false, false):
			gaps.append(since)
			since = 0.0
	var total: float = 0.0
	for gap: float in gaps:
		total += gap
	assert_between(gaps.min() as float, 10.0, 12.0, "the shortest gap is near half the average")
	assert_between(gaps.max() as float, 28.0, 30.0 + STEP, "the longest gap is near one and a half times it")
	assert_almost_eq(total / gaps.size(), 20.0, 1.5)


func test_time_stands_still_in_a_fight() -> void:
	var plan: FlyoverPlan = _plan(10.0, 0.0)
	assert_false(plan.tick(9.0, false, false))
	for i: int in 100:
		assert_false(plan.tick(5.0, true, false))
	assert_false(plan.tick(0.5, false, false), "the fight did not bring it nearer")
	assert_true(plan.tick(0.6, false, false))


func test_the_next_one_waits_until_the_last_is_gone() -> void:
	var plan: FlyoverPlan = _plan(10.0, 0.0)
	assert_false(plan.tick(30.0, false, true))
	assert_true(plan.tick(0.1, false, false))


func test_none_without_an_average() -> void:
	assert_false(_plan(0.0, 0.5).tick(1000.0, false, false))


func test_the_open_air_beyond_the_nearest_edge() -> void:
	var floors: Array[Rect2] = [Rect2(-10, -20, 20, 20)]
	var near: Vector2 = FlyoverPlan.open_lane(floors, Vector2(0, -1))
	assert_gt(near.y, 0.0, "beyond the edge towards the camera")
	assert_lt(near.x, 0.0, "below the floor")
	assert_lt(FlyoverPlan.open_lane(floors, Vector2(0, -17)).y, -20.0, "beyond the far edge")
	assert_eq(FlyoverPlan.open_lane(floors, Vector2(0, -10.5)), Vector2.INF, "the platform fills the view")


func test_where_the_next_floor_joins_is_no_gap() -> void:
	var floors: Array[Rect2] = [Rect2(-10, -20, 20, 20), Rect2(-10, 0, 20, 20)]
	assert_eq(FlyoverPlan.open_lane(floors, Vector2(0, -1)), Vector2.INF)
