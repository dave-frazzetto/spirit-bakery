extends GutTest
## BookTabs: which spell book tabs show and when one is revealed (one onboarding a day), on in-memory settings.

var _settings: BakerySettings


func before_each() -> void:
	GameState.start_new_game()
	_settings = BakerySettings.new()
	_settings.familiars_tab_day = 2
	_settings.upgrades_tab_day = 3
	_settings.hexes_tab_day = 4
	DayCycle.bakery_settings_override = _settings


func after_each() -> void:
	DayCycle.reset_overrides()


func _open_on(day: int) -> StringName:
	GameState.day = day
	return BookTabs.due_tab()


func test_new_game_shows_only_recipes() -> void:
	assert_eq(BookTabs.visible_tabs(), [BookTabs.RECIPES] as Array[StringName])
	assert_false(BookTabs.is_visible(BookTabs.HEXES))
	assert_false(BookTabs.needs_pulse(BookTabs.RECIPES))


func test_tab_due_without_the_tour_flag() -> void:
	assert_eq(_open_on(5), BookTabs.FAMILIARS)
	assert_true(BookTabs.tour_may_start())


func test_tour_counts_as_the_day_onboarding() -> void:
	GameState.day = 2
	BookTabs.record_onboarding()
	assert_eq(BookTabs.due_tab(), &"", "tour today: the reveal waits")
	assert_false(BookTabs.tour_may_start())
	assert_eq(_open_on(3), BookTabs.FAMILIARS, "next day")


func test_reveal_blocks_the_tour_and_other_reveals_today() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	assert_eq(_open_on(2), BookTabs.FAMILIARS)
	BookTabs.mark_revealed(BookTabs.FAMILIARS)
	assert_true(BookTabs.is_visible(BookTabs.FAMILIARS))
	assert_eq(BookTabs.due_tab(), &"", "one a day")
	assert_eq(_open_on(3), BookTabs.UPGRADES)


func test_reveal_before_the_unlock_day_is_not_due() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	assert_eq(_open_on(1), &"")


func test_predecessor_required_in_order() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	assert_eq(_open_on(9), BookTabs.FAMILIARS, "a late player gets the first hidden tab")
	BookTabs.mark_revealed(BookTabs.FAMILIARS)
	assert_eq(_open_on(10), BookTabs.UPGRADES)
	BookTabs.mark_revealed(BookTabs.UPGRADES)
	assert_eq(_open_on(11), BookTabs.HEXES)
	BookTabs.mark_revealed(BookTabs.HEXES)
	assert_eq(_open_on(12), &"")
	assert_eq(BookTabs.visible_tabs(), BookTabs.ORDER)


func test_pulse_until_visited() -> void:
	BookTabs.mark_revealed(BookTabs.FAMILIARS)
	assert_true(BookTabs.needs_pulse(BookTabs.FAMILIARS))
	BookTabs.mark_visited(BookTabs.FAMILIARS)
	assert_false(BookTabs.needs_pulse(BookTabs.FAMILIARS))


func test_reveal_all_quietly_shows_everything_without_pulse() -> void:
	BookTabs.reveal_all_quietly()
	assert_eq(BookTabs.visible_tabs(), BookTabs.ORDER)
	for tab: StringName in BookTabs.ORDER:
		assert_false(BookTabs.needs_pulse(tab))


func test_new_game_resets_the_onboarding_day() -> void:
	BookTabs.mark_revealed(BookTabs.FAMILIARS)
	GameState.start_new_game()
	assert_eq(GameState.book_last_reveal_day, 0)
	assert_false(BookTabs.is_visible(BookTabs.FAMILIARS))
