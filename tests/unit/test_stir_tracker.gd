extends GutTest
## Pointer positions around a centre turned into turns of stirring (SDD 14).

const CENTRE := Vector2(100.0, 100.0)
const RADIUS: float = 100.0
const STEPS: int = 36

var _tracker: StirTracker


func before_each() -> void:
	_tracker = StirTracker.new(0.2, 4.0)


## Circles from angle 0 over [param share] of a turn at [param distance] from the centre; the turns counted.
func _circle(share: float, direction: float = 1.0, distance: float = 80.0, delta: float = 0.1) -> float:
	var total: float = 0.0
	var steps: int = roundi(STEPS * share)
	for i: int in steps + 1:
		var angle: float = direction * TAU * i / STEPS
		total += _tracker.push(CENTRE + Vector2.from_angle(angle) * distance, CENTRE, RADIUS, delta)
	return total


func test_a_full_circle_is_one_turn_in_both_directions() -> void:
	assert_almost_eq(_circle(1.0), 1.0, 0.001)
	_tracker.reset()
	assert_almost_eq(_circle(1.0, -1.0), 1.0, 0.001)


func test_half_a_circle_is_half_a_turn() -> void:
	assert_almost_eq(_circle(0.5), 0.5, 0.001)


func test_changing_direction_keeps_counting() -> void:
	var total: float = _circle(0.25)
	total += _tracker.push(CENTRE + Vector2.from_angle(0.0) * 80.0, CENTRE, RADIUS, 0.1)
	assert_almost_eq(total, 0.5, 0.001)


func test_movement_inside_the_minimum_radius_counts_nothing() -> void:
	assert_eq(_circle(1.0, 1.0, 10.0), 0.0)


func test_coming_back_out_of_the_middle_does_not_jump() -> void:
	_tracker.push(CENTRE + Vector2(80.0, 0.0), CENTRE, RADIUS, 0.1)
	_tracker.push(CENTRE, CENTRE, RADIUS, 0.1)
	assert_eq(_tracker.push(CENTRE + Vector2(-80.0, 0.0), CENTRE, RADIUS, 0.1), 0.0)


func test_reset_forgets_the_last_position() -> void:
	_tracker.push(CENTRE + Vector2(80.0, 0.0), CENTRE, RADIUS, 0.1)
	_tracker.reset()
	assert_eq(_tracker.push(CENTRE + Vector2(0.0, 80.0), CENTRE, RADIUS, 0.1), 0.0)
	assert_almost_eq(_tracker.last_angle(), PI * 0.5, 0.001)


func test_turns_faster_than_the_cap_count_only_up_to_it() -> void:
	_tracker.push(CENTRE + Vector2(80.0, 0.0), CENTRE, RADIUS, 0.01)
	assert_almost_eq(_tracker.push(CENTRE + Vector2(0.0, 80.0), CENTRE, RADIUS, 0.01), 0.04, 0.0001)
