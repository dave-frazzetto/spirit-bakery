extends GutTest
## Pastry Time's timing bar rules (PRD pastry-time-timing-bar): zone layout, a pointer that is a pure function of
## elapsed time, the return sweep meeting red before Good, no press after the sweeps.

const K := preload("res://tests/support/night_shift_kit.gd")
const Z := TimingBarData.Zone


func test_zones_are_good_perfect_good_jinxed_left_to_right() -> void:
	var bar: TimingBarData = K.bar(0.5, 0.1, 0.1, 0.1)
	var kinds: Array = []
	for zone: Array in bar.zones():
		kinds.append(zone[2])
	assert_eq(kinds, [Z.GOOD, Z.PERFECT, Z.GOOD, Z.JINXED])
	assert_eq(bar.zone_at(0.1), Z.NORMAL)
	assert_eq(bar.zone_at(0.42), Z.GOOD)
	assert_eq(bar.zone_at(0.5), Z.PERFECT)
	assert_eq(bar.zone_at(0.58), Z.GOOD)
	assert_eq(bar.zone_at(0.7), Z.JINXED)
	assert_eq(bar.zone_at(0.9), Z.NORMAL)


func test_zones_running_past_the_end_are_cut() -> void:
	var bar: TimingBarData = K.bar(0.9, 0.1, 0.1, 0.2)
	for zone: Array in bar.zones():
		assert_between(float(zone[0]), 0.0, 1.0)
		assert_between(float(zone[1]), 0.0, 1.0)
	assert_eq(bar.zone_at(1.0), Z.GOOD, "the Jinxed zone fell off the end")


func test_pointer_sweeps_back_and_forth_and_is_deterministic() -> void:
	var bar: TimingBarData = K.bar(0.5, 0.1, 0.1, 0.1, 2.0)
	assert_almost_eq(TimingBar.pointer_at(bar, 0.0), 0.0, 0.0001)
	assert_almost_eq(TimingBar.pointer_at(bar, 1.0), 0.5, 0.0001)
	assert_almost_eq(TimingBar.pointer_at(bar, 2.0), 1.0, 0.0001, "end of the outward sweep")
	assert_almost_eq(TimingBar.pointer_at(bar, 3.0), 0.5, 0.0001, "half way back")
	assert_almost_eq(TimingBar.pointer_at(bar, 4.0), 0.0, 0.0001)
	assert_eq(TimingBar.pointer_at(bar, 1.37), TimingBar.pointer_at(bar, 1.37), "same time, same place")


func test_every_motion_stays_on_the_bar_and_never_turns_back_inside_a_sweep() -> void:
	for motion: int in TimingBarData.Motion.size():
		var bar: TimingBarData = K.bar()
		bar.motion = motion as TimingBarData.Motion
		bar.motion_strength = 0.9
		bar.surges = 3
		assert_almost_eq(TimingBar.shape(bar, 0.0), 0.0, 0.0001)
		assert_almost_eq(TimingBar.shape(bar, 1.0), 1.0, 0.0001)
		var last: float = -1.0
		for i: int in 101:
			var x: float = TimingBar.shape(bar, i / 100.0)
			assert_true(x >= last - 0.000001, "motion %d moves one way at %d" % [motion, i])
			last = x


func test_return_sweep_meets_red_before_the_right_good_zone() -> void:
	var bar: TimingBarData = K.bar(0.5, 0.1, 0.1, 0.1, 1.0)
	var seen: Array = []
	var t: float = 1.0
	while t < 2.0:
		var zone: int = TimingBar.press(bar, t)
		if zone != Z.NORMAL and (seen.is_empty() or seen.back() != zone):
			seen.append(zone)
		t += 0.005
	assert_eq(seen.slice(0, 2), [Z.JINXED, Z.GOOD], "coming back, the pointer crosses red first")


func test_press_on_the_sweet_spot_is_perfect_for_every_motion() -> void:
	for motion: int in TimingBarData.Motion.size():
		var bar: TimingBarData = K.bar(0.7, 0.06, 0.06, 0.06, 1.3)
		bar.motion = motion as TimingBarData.Motion
		bar.motion_strength = 0.8
		assert_eq(TimingBar.press(bar, TimingBar.time_at(bar, 0.7)), Z.PERFECT, "motion %d" % motion)


func test_no_press_times_out_after_the_sweeps() -> void:
	var bar: TimingBarData = K.bar(0.5, 0.1, 0.1, 0.1, 1.5)
	assert_false(TimingBar.timed_out(bar, 4.4, 3))
	assert_true(TimingBar.timed_out(bar, 4.5, 3))
	assert_almost_eq(TimingBar.timeout_seconds(bar, 3), 4.5, 0.0001)
