extends GutTest
## Popularity: the shop-wide score and how it scales the cafe sessions (PRD cafe-and-popularity FR-1, FR-2, FR-4,
## FR-14). In-memory BakerySettings; numbers come from the settings.

var _settings: BakerySettings


func before_each() -> void:
	_settings = BakerySettings.new()
	_settings.popularity_start = 10
	_settings.popularity_min = 0
	_settings.popularity_max = 100
	_settings.serve_win_popularity = 4
	_settings.serve_fail_factor = 0.5
	_settings.customers_per_session_base = 8
	_settings.customers_per_session_max = 16
	_settings.arrival_interval_seconds_low = 14.0
	_settings.arrival_interval_seconds_high = 6.0
	DayCycle.bakery_settings_override = _settings
	GameState.start_new_game()


func after_each() -> void:
	DayCycle.reset_overrides()
	GameState.start_new_game()


func test_new_game_starts_at_the_start_value() -> void:
	assert_eq(Popularity.value(), _settings.popularity_start)


func test_change_clamps_and_signals_the_applied_delta() -> void:
	watch_signals(EventBus)
	assert_eq(Popularity.change(5), 5)
	assert_eq(GameState.popularity, _settings.popularity_start + 5)
	assert_signal_emitted_with_parameters(EventBus, "popularity_changed", [_settings.popularity_start + 5, 5])
	var applied: int = Popularity.change(-1000)
	assert_eq(GameState.popularity, _settings.popularity_min, "clamped at the minimum")
	assert_eq(applied, _settings.popularity_min - (_settings.popularity_start + 5), "the delta actually applied")
	assert_eq(Popularity.set_value(1000), _settings.popularity_max - _settings.popularity_min)
	assert_eq(GameState.popularity, _settings.popularity_max, "clamped at the maximum")


func test_no_signal_when_nothing_moves() -> void:
	Popularity.set_value(_settings.popularity_max)
	watch_signals(EventBus)
	assert_eq(Popularity.change(3), 0)
	assert_eq(Popularity.change(0), 0)
	assert_signal_not_emitted(EventBus, "popularity_changed")


func test_win_and_fail_amounts() -> void:
	assert_eq(Popularity.win_amount(_settings), _settings.serve_win_popularity)
	assert_eq(Popularity.fail_amount(_settings), roundi(_settings.serve_win_popularity * _settings.serve_fail_factor))
	var start: int = GameState.popularity
	assert_eq(Popularity.win(), _settings.serve_win_popularity)
	assert_eq(Popularity.fail(), -Popularity.fail_amount(_settings))
	assert_eq(GameState.popularity, start + Popularity.win_amount(_settings) - Popularity.fail_amount(_settings))


func test_guests_scale_from_base_to_max() -> void:
	assert_eq(Popularity.guests_for(_settings.popularity_min, _settings), _settings.customers_per_session_base)
	assert_eq(Popularity.guests_for(_settings.popularity_max, _settings), _settings.customers_per_session_max)
	var half: int = roundi((_settings.popularity_min + _settings.popularity_max) / 2.0)
	assert_eq(Popularity.guests_for(half, _settings),
			roundi((_settings.customers_per_session_base + _settings.customers_per_session_max) / 2.0))
	assert_true(Popularity.guests_for(half + 10, _settings) >= Popularity.guests_for(half, _settings), "never fewer")


func test_arrival_interval_shrinks_with_popularity() -> void:
	assert_almost_eq(Popularity.arrival_interval_for(_settings.popularity_min, _settings),
			_settings.arrival_interval_seconds_low, 0.001)
	assert_almost_eq(Popularity.arrival_interval_for(_settings.popularity_max, _settings),
			_settings.arrival_interval_seconds_high, 0.001)
	var half: int = roundi((_settings.popularity_min + _settings.popularity_max) / 2.0)
	assert_almost_eq(Popularity.arrival_interval_for(half, _settings),
			(_settings.arrival_interval_seconds_low + _settings.arrival_interval_seconds_high) / 2.0, 0.001)
	Popularity.set_value(_settings.popularity_max)
	assert_almost_eq(Popularity.arrival_interval(), _settings.arrival_interval_seconds_high, 0.001)
