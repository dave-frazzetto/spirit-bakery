extends GutTest
## Card flight tunables: tier lookups never read out of range, bursts stay under the web budget.


func test_tier_lookups_clamp() -> void:
	var s := CardFlightSettings.new()
	s.tier_scales = [1.0, 2.0] as Array[float]
	s.tier_tints = [Color.RED, Color.GREEN] as Array[Color]
	assert_eq(s.start_scale(false, 9), s.first_start_scale * 2.0)
	assert_eq(s.start_scale(true, -3), s.replay_start_scale)
	assert_eq(s.tier_tint(9), Color.GREEN)
	assert_eq(s.tier_tint(-1), Color.RED)


func test_empty_tier_lists_fall_back() -> void:
	var s := CardFlightSettings.new()
	s.tier_scales = [] as Array[float]
	s.tier_burst_scales = [] as Array[float]
	s.tier_tints = [] as Array[Color]
	assert_eq(s.start_scale(false, 2), s.first_start_scale)
	assert_eq(s.burst_size(true, 2), s.replay_burst_size)
	assert_eq(s.trail_points(false, 1), s.first_trail_points)
	assert_eq(s.tier_tint(2), Color.WHITE)


func test_burst_never_exceeds_the_budget() -> void:
	var s := CardFlightSettings.new()
	s.first_burst_particles = 30
	s.tier_burst_scales = [50.0] as Array[float]
	assert_eq(s.burst_particles(false, 0), CardFlightSettings.MAX_BURST_PARTICLES)


func test_kind_colours_differ_per_kind() -> void:
	var s := CardFlightSettings.new()
	s.attack_color = Color.RED
	s.defense_color = Color.BLUE
	s.utility_color = Color.GREEN
	assert_eq(s.kind_color(CardData.Kind.ATTACK), Color.RED)
	assert_eq(s.kind_color(CardData.Kind.DEFENSE), Color.BLUE)
	assert_eq(s.kind_color(CardData.Kind.UTILITY), Color.GREEN)


func test_default_file_loads_with_positive_times() -> void:
	var s := CardFlightSettings.load_default()
	assert_gt(s.first_seconds, 0.0)
	assert_gt(s.replay_seconds, 0.0)
	assert_gt(s.min_seconds, 0.0)
