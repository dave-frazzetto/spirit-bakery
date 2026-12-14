extends GutTest
## Obi's cast tunables (playtest 13/12): the tier lookups never read out of range, whatever the designer sets.


func test_tier_lookups_clamp_to_the_lists() -> void:
	var s := CastSettings.new()
	s.tier_colors = [Color.RED, Color.GREEN]
	s.tier_glow_sizes = [1.0]
	s.tier_scales = [2.0, 3.0]
	assert_eq(s.tier_color(0), Color.RED)
	assert_eq(s.tier_color(9), Color.GREEN, "above the last tier: the last entry")
	assert_eq(s.tier_color(-1), Color.RED)
	assert_eq(s.tier_glow_size(3), 1.0)
	assert_eq(s.tier_scale(1), 3.0)


func test_empty_tier_lists_fall_back() -> void:
	var s := CastSettings.new()
	s.tier_colors = []
	s.tier_glow_sizes = []
	s.tier_scales = []
	assert_eq(s.tier_color(2), Color.WHITE)
	assert_eq(s.tier_glow_size(2), 1.0)
	assert_eq(s.tier_scale(2), 1.0)


func test_each_kind_has_its_own_colour() -> void:
	var s := CastSettings.new()
	s.bolt_color = Color.RED
	s.ward_color = Color.BLUE
	s.sparkle_color = Color.GREEN
	assert_eq(s.kind_color(CardData.Kind.ATTACK), Color.RED)
	assert_eq(s.kind_color(CardData.Kind.DEFENSE), Color.BLUE)
	assert_eq(s.kind_color(CardData.Kind.UTILITY), Color.GREEN)


func test_default_resource_loads() -> void:
	var s: CastSettings = load(CastSettings.DEFAULT_PATH) as CastSettings
	assert_not_null(s)
	assert_gt(s.duration, 0.0)
	assert_eq(s.tier_colors.size(), s.tier_glow_sizes.size(), "one glow size per tier colour")
