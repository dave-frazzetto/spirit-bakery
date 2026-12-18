extends GutTest
## The card flight plan (SDD 9): kind -> destinations, first fire vs replay, speed scaling, instant.

const A := CardData.Kind.ATTACK
const D := CardData.Kind.DEFENSE
const U := CardData.Kind.UTILITY


func _settings() -> CardFlightSettings:
	var s := CardFlightSettings.new()
	s.first_seconds = 0.3
	s.replay_seconds = 0.1
	s.utility_time_scale = 2.0
	s.min_seconds = 0.04
	return s


func _build(kind: int, replay: bool, aimed: Array[int], living: Array[int], sweep: bool = false,
		speed: float = 1.0, instant: bool = false, s: CardFlightSettings = null) -> CardFlightPlan:
	return CardFlightPlan.build(kind, replay, aimed, living, sweep, speed, instant, s if s != null else _settings())


func test_attack_goes_to_the_aimed_slot() -> void:
	var p := _build(A, false, [1] as Array[int], [0, 1, 2] as Array[int])
	assert_eq(p.legs.size(), 1)
	assert_eq(p.legs[0].slot, 1)
	assert_eq(p.legs[0].shape, CardFlightPlan.Shape.STREAK)


func test_dead_aimed_slot_falls_back_to_first_living() -> void:
	var p := _build(A, false, [1] as Array[int], [0, 2] as Array[int])
	assert_eq(p.legs.size(), 1)
	assert_eq(p.legs[0].slot, 0)


func test_sweep_one_leg_per_living_enemy() -> void:
	var p := _build(A, false, [0] as Array[int], [0, 2, 3] as Array[int], true)
	assert_eq(p.legs.size(), 3)
	p = _build(A, false, [0] as Array[int], [2] as Array[int], true)
	assert_eq(p.legs.size(), 1)
	assert_eq(p.legs[0].slot, 2)


func test_defense_goes_to_the_witch() -> void:
	var p := _build(D, false, [0] as Array[int], [0] as Array[int])
	assert_eq(p.legs.size(), 1)
	assert_eq(p.legs[0].slot, CombatStage.WITCH)
	assert_eq(p.legs[0].shape, CardFlightPlan.Shape.FLY_TO)


func test_utility_loops_and_never_targets() -> void:
	var p := _build(U, false, [0] as Array[int], [0, 1] as Array[int])
	assert_eq(p.legs.size(), 1)
	assert_eq(p.legs[0].slot, CardFlightPlan.NO_SLOT)
	assert_eq(p.legs[0].shape, CardFlightPlan.Shape.LOOP)


func test_first_fire_is_longer_than_a_replay() -> void:
	var first := _build(A, false, [0] as Array[int], [0] as Array[int])
	var again := _build(A, true, [0] as Array[int], [0] as Array[int])
	assert_gt(first.land_time(), again.land_time())
	assert_almost_eq(_build(U, false, [] as Array[int], [] as Array[int]).land_time(), first.land_time() * 2.0, 0.0001)


func test_speed_scales_with_a_floor() -> void:
	var one := _build(A, false, [0] as Array[int], [0] as Array[int])
	var two := _build(A, false, [0] as Array[int], [0] as Array[int], false, 2.0)
	assert_almost_eq(two.land_time(), one.land_time() / 2.0, 0.0001)
	var four := _build(A, true, [0] as Array[int], [0] as Array[int], false, 4.0)
	assert_almost_eq(four.land_time(), 0.04, 0.0001)


func test_instant_or_no_enemy_is_empty() -> void:
	assert_true(_build(A, false, [0] as Array[int], [0] as Array[int], false, 1.0, true).is_empty())
	assert_true(_build(D, false, [] as Array[int], [] as Array[int], false, 1.0, true).is_empty())
	assert_true(_build(A, false, [0] as Array[int], [] as Array[int]).is_empty())
	assert_eq(_build(A, false, [] as Array[int], [] as Array[int]).land_time(), 0.0)


func test_flattened_first_equals_replay() -> void:
	var s := _settings()
	s.first_seconds = s.replay_seconds
	var first := _build(A, false, [0] as Array[int], [0] as Array[int], false, 1.0, false, s)
	var again := _build(A, true, [0] as Array[int], [0] as Array[int], false, 1.0, false, s)
	assert_eq(first.land_time(), again.land_time())
