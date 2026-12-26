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


## Turns per second counted over 4 seconds of steady circling at [param speed] turns per second, drawn at
## [param display_hz] with a pointer that reports at [param pointer_hz].
func _counted_speed(speed: float, display_hz: float, pointer_hz: float) -> float:
	_tracker.reset()
	var seconds: float = 4.0
	var total: float = 0.0
	for frame: int in roundi(seconds * display_hz):
		var reported_at: float = floorf(frame / display_hz * pointer_hz) / pointer_hz
		var position: Vector2 = CENTRE + Vector2.from_angle(TAU * speed * reported_at) * 80.0
		total += _tracker.push(position, CENTRE, RADIUS, 1.0 / display_hz)
	return total / seconds


func test_a_pointer_slower_than_the_display_loses_no_turns_under_the_cap() -> void:
	for rates: Vector2 in [Vector2(60, 60), Vector2(120, 60), Vector2(144, 60), Vector2(240, 60), Vector2(240, 125)]:
		assert_almost_eq(_counted_speed(3.0, rates.x, rates.y), 3.0, 0.1, "display %d, pointer %d" % [rates.x, rates.y])


func test_the_cap_holds_over_time_whatever_the_rates() -> void:
	for rates: Vector2 in [Vector2(60, 60), Vector2(144, 60), Vector2(240, 125)]:
		var counted: float = _counted_speed(8.0, rates.x, rates.y)
		assert_almost_eq(counted, 4.0, 0.15, "display %d, pointer %d" % [rates.x, rates.y])


func test_a_jump_across_the_middle_counts_nothing() -> void:
	_tracker.push(CENTRE + Vector2(80.0, 0.0), CENTRE, RADIUS, 0.1)
	assert_eq(_tracker.push(CENTRE + Vector2(-80.0, 0.0), CENTRE, RADIUS, 0.1), 0.0)
	assert_gt(_tracker.push(CENTRE + Vector2(-80.0, 20.0), CENTRE, RADIUS, 0.1), 0.0, "and goes on from there")


## The pad's rule over [param points] (offsets from the centre) with a reference circle of half the radius.
func _travel(points: Array[Vector2], delta: float = 0.1) -> float:
	_tracker.reset()
	var total: float = 0.0
	for point: Vector2 in points:
		total += _tracker.push_travel(CENTRE + point, CENTRE, RADIUS, 0.5, delta)
	return total


## A closed oval round [param middle] with these half axes.
func _oval(middle: Vector2, half_width: float, half_height: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i: int in STEPS + 1:
		var angle: float = TAU * i / STEPS
		points.append(middle + Vector2(cos(angle) * half_width, sin(angle) * half_height))
	return points


func test_the_pad_counts_a_turn_per_reference_circumference() -> void:
	assert_almost_eq(_travel(_oval(Vector2.ZERO, 50.0, 50.0)), 1.0, 0.01)
	assert_almost_eq(_travel(_oval(Vector2(40.0, 30.0), 25.0, 25.0)), 0.5, 0.01, "off centre, not around the middle")


func test_the_pad_counts_a_scribble_through_the_middle() -> void:
	var points: Array[Vector2] = []
	for i: int in 9:
		points.append(Vector2(-40.0 if i % 2 == 0 else 40.0, 0.0))
	assert_almost_eq(_travel(points, 0.2), 8.0 * 80.0 / (TAU * 50.0), 0.001)


func test_the_pad_keeps_the_speed_cap() -> void:
	var points: Array[Vector2] = [Vector2(-90.0, 0.0), Vector2(90.0, 0.0)]
	assert_almost_eq(_travel(points, 0.05), 0.2, 0.0001)


func test_the_pad_does_not_count_the_landing_and_points_at_the_thumb() -> void:
	assert_eq(_travel([Vector2(0.0, 80.0)] as Array[Vector2]), 0.0)
	assert_almost_eq(_tracker.last_angle(), PI * 0.5, 0.001)
