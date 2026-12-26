extends GutTest
## Pastry Time's bake rules (SDD 14) on an in-memory bake: zones 40..80, a press or a turn adds 10, both gauges sink 10
## per second, the ring takes 2 s, one second of jinx grace, clearing twice as fast.

const K := preload("res://tests/support/night_shift_kit.gd")
const Status := CauldronBake.Status

var _bake: CauldronBake


func before_each() -> void:
	_bake = CauldronBake.new(K.bake(), K.settings())


## Presses and stirs from empty to [param level] on both gauges without time passing.
func _lift(level: float) -> void:
	_bake.step(0.0, roundi(level / 10.0), level / 10.0)


func test_heat_rises_per_press_and_sinks_over_time() -> void:
	_bake.step(0.0, 3, 0.0)
	assert_almost_eq(_bake.heat, 30.0, 0.001)
	assert_eq(_bake.stir, 0.0)
	_bake.step(1.0)
	assert_almost_eq(_bake.heat, 20.0, 0.001)


func test_stir_rises_per_turn_counted_continuously_and_sinks() -> void:
	_bake.step(0.0, 0, 2.5)
	assert_almost_eq(_bake.stir, 25.0, 0.001)
	assert_eq(_bake.heat, 0.0)
	_bake.step(1.0)
	assert_almost_eq(_bake.stir, 15.0, 0.001)


func test_levels_are_clamped() -> void:
	_bake.step(0.0, 50, 50.0)
	assert_eq(_bake.heat, 100.0)
	assert_eq(_bake.stir, 100.0)
	_bake = CauldronBake.new(K.bake(), K.settings())
	_bake.step(30.0)
	assert_eq(_bake.heat, 0.0)
	assert_eq(_bake.stir, 0.0)


func test_the_ring_fills_only_with_both_gauges_in_their_zones() -> void:
	_bake.step(0.0, 7, 0.0)
	_bake.step(0.5)
	assert_eq(_bake.charge, 0.0, "heat alone does not fill")
	_bake.step(0.0, 0, 7.0)
	assert_true(_bake.both_in_zone())
	_bake.step(0.5)
	assert_almost_eq(_bake.charge, 0.25, 0.001)


func test_a_full_ring_takes_the_charge_time_and_bakes() -> void:
	_lift(70.0)
	assert_eq(_bake.step(1.9), Status.RUNNING)
	assert_eq(_bake.step(0.1), Status.BAKED)
	assert_eq(_bake.charge, 1.0)


func test_the_ring_drains_at_half_speed_and_does_not_reset() -> void:
	_lift(50.0)
	_bake.step(0.5)
	assert_almost_eq(_bake.charge, 0.25, 0.001)
	# Both sit at 45 now: half a second more in the zone, then half a second below it.
	_bake.step(1.0)
	assert_false(_bake.both_in_zone())
	assert_almost_eq(_bake.charge, 0.375, 0.01)
	var before: float = _bake.charge
	_bake.step(0.4)
	assert_almost_eq(_bake.charge, before - 0.1, 0.001)
	assert_gt(_bake.charge, 0.0)


func test_the_jinx_of_either_gauge_ends_the_bake_at_the_grace_time() -> void:
	for gauge: int in 2:
		_bake = CauldronBake.new(K.bake(), K.settings())
		_bake.step(0.0, 10 if gauge == 0 else 0, 10.0 if gauge == 1 else 0.0)
		assert_true(_bake.in_jinx())
		assert_eq(_bake.step(0.9), Status.RUNNING)
		assert_almost_eq(_bake.jinx, 0.9, 0.001)
		assert_eq(_bake.step(0.15), Status.JINXED, "gauge %d" % gauge)


func test_the_gap_between_the_zone_and_the_jinx_drains_the_ring_but_never_jinxes() -> void:
	var data: CauldronBakeData = K.bake()
	data.heat_jinx_start = 90.0
	data.stir_jinx_start = 90.0
	for levels: Vector2 in [Vector2(85.0, 60.0), Vector2(60.0, 85.0)]:
		_bake = CauldronBake.new(data, K.settings())
		_bake.pin_levels(60.0, 60.0)
		_bake.step(1.0)
		_bake.pin_levels(levels.x, levels.y)
		assert_false(_bake.in_jinx())
		_bake.step(0.4)
		assert_almost_eq(_bake.charge, 0.4, 0.001)
		assert_eq(_bake.step(5.0), Status.RUNNING)
		assert_eq(_bake.jinx, 0.0)
	_bake.pin_levels(90.0, 60.0)
	assert_true(_bake.in_jinx(), "the jinx start belongs to the jinx range")


func test_the_jinx_area_can_sit_below_the_zone() -> void:
	var data: CauldronBakeData = K.bake()
	data.heat_jinx_start = 10.0
	data.heat_jinx_end = 30.0
	assert_true(data.broken_limits().is_empty())
	_bake = CauldronBake.new(data, K.settings())
	assert_eq(_bake.step(5.0), Status.RUNNING, "an untouched pot waits")
	for harmless: float in [35.0, 60.0, 95.0]:
		_bake.pin_levels(harmless, 0.0)
		assert_false(_bake.in_jinx())
	_bake.pin_levels(20.0, 0.0)
	assert_eq(_bake.step(1.1), Status.JINXED)
	data.heat_jinx_end = 50.0
	assert_eq(data.broken_limits().size(), 1, "overlaps the zone from below")
	assert_true(data.check.contains("overlaps"))


func test_the_jinx_clears_twice_as_fast_after_pulling_back() -> void:
	# 85 heat is half a second above the zone.
	_bake.pin_levels(85.0, 0.0)
	_bake.step(0.6)
	assert_almost_eq(_bake.jinx, 0.6, 0.001)
	_bake.pin_levels(60.0, 0.0)
	_bake.step(0.1)
	assert_almost_eq(_bake.jinx, 0.4, 0.001)
	_bake.step(1.0)
	assert_eq(_bake.jinx, 0.0)


func test_a_jinx_ends_the_bake_whatever_the_ring_shows_and_drains_it_meanwhile() -> void:
	_lift(70.0)
	_bake.step(1.8)
	var charged: float = _bake.charge
	assert_gt(charged, 0.8)
	_bake.step(0.0, 10, 0.0)
	_bake.step(0.5)
	assert_lt(_bake.charge, charged, "the ring drains in the jinx range")
	assert_eq(_bake.step(0.6), Status.JINXED)


func test_a_finished_bake_no_longer_changes() -> void:
	_lift(70.0)
	_bake.step(2.0)
	var heat: float = _bake.heat
	assert_eq(_bake.step(5.0, 10, 10.0), Status.BAKED)
	assert_eq(_bake.heat, heat)
	assert_eq(_bake.charge, 1.0)


func test_idle_forever_stays_running() -> void:
	assert_eq(_bake.step(600.0), Status.RUNNING)
	assert_eq(_bake.charge, 0.0)
	assert_eq(_bake.jinx, 0.0)


func test_one_long_step_is_like_many_short_ones() -> void:
	var other := CauldronBake.new(K.bake(), K.settings())
	_bake.step(1.5, 7, 9.0)
	other.step(0.0, 7, 0.0)
	for i: int in 180:
		other.step(1.5 / 180.0, 0, 9.0 / 180.0)
	assert_almost_eq(_bake.heat, other.heat, 0.001)
	assert_almost_eq(_bake.stir, other.stir, 0.001)
	assert_almost_eq(_bake.charge, other.charge, 0.001)
	assert_almost_eq(_bake.jinx, other.jinx, 0.001)


func test_pinned_levels_hold_while_the_meters_run() -> void:
	_bake.pin_levels(60.0, 60.0)
	_bake.step(1.0, 5, 5.0)
	assert_eq(_bake.heat, 60.0)
	assert_eq(_bake.stir, 60.0)
	assert_almost_eq(_bake.charge, 0.5, 0.001)


func test_the_limits_of_a_bake() -> void:
	assert_true(K.bake().broken_limits().is_empty())
	var wide_press: CauldronBakeData = K.bake()
	wide_press.heat_per_press = 40.0
	assert_eq(wide_press.broken_limits().size(), 1, "one press as big as the zone")
	var mashing: CauldronBakeData = K.bake()
	mashing.heat_fall_per_sec = 41.0
	mashing.stir_fall_per_sec = 26.0
	assert_eq(mashing.broken_limits().size(), 2, "over 4 presses and 2.5 turns per second")
	var edges: CauldronBakeData = K.bake()
	edges.heat_zone_start = 0.0
	edges.stir_zone_end = 100.0
	assert_eq(edges.broken_limits().size(), 2, "no low range, a jinx area inside the zone")
	var no_jinx: CauldronBakeData = K.bake()
	no_jinx.heat_jinx_start = 100.0
	assert_eq(no_jinx.broken_limits().size(), 1, "no jinx range")
