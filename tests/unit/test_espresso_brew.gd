extends GutTest
## EspressoBrew: the espresso mini game's rules (PRD cafe-and-popularity FR-24, FR-26, FR-30). In-memory settings and
## drink menu; the pour time comes from the fixture settings.

const S := EspressoBrew.Stage

var _settings: BakerySettings
var _menu: DrinkMenu
var _single: DrinkData
var _double: DrinkData
var _milky: DrinkData


func before_each() -> void:
	_settings = BakerySettings.new()
	_settings.brew_pour_seconds = 2.0
	_single = _drink(&"single", 1, false)
	_double = _drink(&"double", 2, false)
	_milky = _drink(&"milky", 1, true)
	_menu = DrinkMenu.new()
	_menu.drinks = [_milky, _single, _double] as Array[DrinkData]


func _drink(id: StringName, shots: int, milk: bool) -> DrinkData:
	var d := DrinkData.new()
	d.id = id
	d.shots = shots
	d.needs_milk = milk
	d.price = 1
	return d


## A brew taken to PLACED with [param grinds] grinder clicks.
func _placed(grinds: int) -> EspressoBrew:
	var brew := EspressoBrew.new(_settings, _menu)
	for i: int in grinds:
		brew.grind()
	assert_true(brew.drop_cup_on_machine(), "the grounds go into the portafilter")
	assert_eq(brew.stage(), S.LOADED)
	assert_true(brew.drop_cup_on_machine(), "the cup goes under the portafilter")
	assert_eq(brew.stage(), S.PLACED)
	return brew


func _brewed(grinds: int) -> EspressoBrew:
	var brew: EspressoBrew = _placed(grinds)
	assert_true(brew.brew())
	brew.advance(_settings.brew_pour_seconds)
	assert_true(brew.is_finished())
	return brew


func test_one_grind_makes_a_single_espresso() -> void:
	var result: EspressoBrew.Result = _brewed(1).result()
	assert_not_null(result)
	assert_eq(result.shots, 1)
	assert_false(result.milk, "no milk in stage 3")
	assert_eq(result.drink, _single, "matched by shots, the milk drink skipped")
	assert_eq(result.drink_id(), &"single")


func test_two_grinds_make_a_double_and_more_clicks_are_ignored() -> void:
	var brew := EspressoBrew.new(_settings, _menu)
	assert_true(brew.grind(), "the first click takes a cup and grinds")
	assert_eq(brew.stage(), S.GROUND)
	assert_true(brew.grind())
	assert_eq(brew.grounds(), EspressoBrew.MAX_SHOTS)
	assert_false(brew.can_grind())
	assert_false(brew.grind(), "the grinder caps at a double")
	assert_eq(brew.grounds(), EspressoBrew.MAX_SHOTS, "it never wraps back to a single")
	assert_eq(_brewed(2).result().drink, _double)


func test_brew_only_after_loading_and_placing() -> void:
	var brew := EspressoBrew.new(_settings, _menu)
	assert_false(brew.brew(), "no cup")
	assert_false(brew.drop_cup_on_machine(), "no cup to load")
	brew.take_cup()
	assert_false(brew.drop_cup_on_machine(), "an empty cup has no grounds to load")
	assert_false(brew.place_under_portafilter(), "nothing loaded")
	brew.grind()
	assert_false(brew.brew(), "grounds still in the cup")
	assert_false(brew.place_under_portafilter(), "load first")
	brew.load_into_machine()
	assert_false(brew.grind(), "the cup left the grinder")
	assert_false(brew.brew(), "the cup is not under the portafilter")
	brew.place_under_portafilter()
	assert_true(brew.can_brew())
	assert_true(brew.brew())
	assert_false(brew.brew(), "already pouring")
	assert_false(brew.can_drag_cup(), "the cup stays put while it pours")


func test_the_pour_lasts_the_settings_time_and_ends_by_itself() -> void:
	var brew: EspressoBrew = _placed(1)
	brew.brew()
	assert_true(brew.is_brewing())
	assert_false(brew.advance(_settings.brew_pour_seconds * 0.5))
	assert_almost_eq(brew.pour_ratio(), 0.5, 0.001)
	assert_null(brew.result(), "unfinished: no drink yet")
	assert_true(brew.advance(_settings.brew_pour_seconds * 0.5), "the pour ends by itself")
	assert_true(brew.is_finished())
	assert_eq(brew.pour_ratio(), 1.0)
	assert_false(brew.advance(1.0), "nothing more to pour")


func test_trash_resets_the_brew() -> void:
	var brew: EspressoBrew = _placed(2)
	assert_true(brew.trash())
	assert_eq(brew.stage(), S.NONE)
	assert_eq(brew.grounds(), 0, "the portafilter is knocked out too")
	assert_false(brew.has_cup())
	assert_false(brew.trash(), "nothing to throw away")
	assert_true(brew.grind(), "a new cup and a new grind")
	assert_eq(brew.grounds(), 1)
	var done: EspressoBrew = _brewed(1)
	done.trash()
	assert_null(done.result(), "a trashed drink is gone")


func test_a_pouring_cup_cannot_be_trashed() -> void:
	var brew: EspressoBrew = _placed(2)
	assert_true(brew.brew())
	assert_false(brew.trash(), "the cup cannot leave the machine while it pours")
	assert_eq(brew.stage(), S.BREWING)
	assert_eq(brew.grounds(), 2, "the pour goes on untouched")


func test_result_is_null_until_brewed() -> void:
	var brew := EspressoBrew.new(_settings, _menu)
	assert_null(brew.result(), "nothing")
	brew.grind()
	assert_null(brew.result(), "grounds only")
	brew.load_into_machine()
	brew.place_under_portafilter()
	assert_null(brew.result(), "not brewed")


func test_a_cup_no_menu_drink_matches_has_no_drink() -> void:
	_menu.drinks = [_milky] as Array[DrinkData]
	var result: EspressoBrew.Result = _brewed(1).result()
	assert_not_null(result, "the cup is finished")
	assert_null(result.drink)
	assert_eq(result.drink_id(), &"")


func test_drink_lookup_by_shots_and_milk() -> void:
	assert_eq(_menu.matching(1, false), _single)
	assert_eq(_menu.matching(2, false), _double)
	assert_eq(_menu.matching(1, true), _milky)
	assert_null(_menu.matching(2, true))
	assert_eq(_menu.find(&"double"), _double)
	assert_null(_menu.find(&"nope"))


#region Stage 4: milk (PRD FR-25)
func _milk_settings() -> void:
	_settings.milk_fill_target_min = 0.6
	_settings.milk_fill_target_max = 0.8
	_settings.milk_fill_per_second = 0.5
	_settings.milk_start_celsius = 5.0
	_settings.steam_target_min_celsius = 60.0
	_settings.steam_target_max_celsius = 70.0
	_settings.steam_rise_per_second = 10.0


## Seconds the carton must pour (or the wand steam) to reach the middle of [param from]..[param to] at [param rate].
func _to_middle(from: float, to: float, start: float, rate: float) -> float:
	return ((from + to) * 0.5 - start) / rate


## A steamer brew whose jug was filled into the zone (FILLED).
func _filled(brew: EspressoBrew) -> void:
	assert_true(brew.start_fill())
	brew.advance(_to_middle(_settings.milk_fill_target_min, _settings.milk_fill_target_max, 0.0,
			_settings.milk_fill_per_second))
	assert_true(brew.stop_fill())
	assert_eq(brew.jug(), EspressoBrew.Milk.FILLED)


func _steamed(brew: EspressoBrew) -> void:
	_filled(brew)
	assert_true(brew.start_steam())
	brew.advance(_to_middle(_settings.steam_target_min_celsius, _settings.steam_target_max_celsius,
			_settings.milk_start_celsius, _settings.steam_rise_per_second))
	assert_true(brew.stop_steam())
	assert_eq(brew.jug(), EspressoBrew.Milk.STEAMED)


func _steamer_brewed(grinds: int) -> EspressoBrew:
	var brew := EspressoBrew.new(_settings, _menu, true)
	for i: int in grinds:
		brew.grind()
	brew.drop_cup_on_machine()
	brew.drop_cup_on_machine()
	brew.brew()
	brew.advance(_settings.brew_pour_seconds)
	assert_true(brew.is_finished())
	return brew


func test_fill_stopped_in_the_zone_is_a_good_fill() -> void:
	_milk_settings()
	var brew := EspressoBrew.new(_settings, _menu, true)
	assert_true(brew.start_fill())
	brew.advance(_settings.milk_fill_target_min * 0.5 / _settings.milk_fill_per_second)
	assert_true(brew.stop_fill())
	assert_eq(brew.jug(), EspressoBrew.Milk.EMPTY, "below the zone: top it up")
	assert_false(brew.start_steam(), "too little milk to steam")
	assert_true(brew.start_fill(), "a top-up")
	brew.advance(_to_middle(_settings.milk_fill_target_min, _settings.milk_fill_target_max, brew.fill_level(),
			_settings.milk_fill_per_second))
	assert_true(brew.stop_fill())
	assert_eq(brew.jug(), EspressoBrew.Milk.FILLED)
	assert_between(brew.fill_level(), _settings.milk_fill_target_min, _settings.milk_fill_target_max)


func test_overfilling_ruins_the_milk_until_the_jug_is_trashed() -> void:
	_milk_settings()
	var brew := EspressoBrew.new(_settings, _menu, true)
	brew.start_fill()
	assert_true(brew.advance((_settings.milk_fill_target_max + 0.05) / _settings.milk_fill_per_second),
			"the jug overflows by itself")
	assert_eq(brew.jug(), EspressoBrew.Milk.RUINED)
	assert_true(brew.is_overfilled())
	assert_false(brew.stop_fill(), "it already spilled")
	assert_false(brew.start_steam())
	assert_false(brew.start_fill())
	assert_true(brew.trash_jug())
	assert_eq(brew.jug(), EspressoBrew.Milk.EMPTY)
	assert_eq(brew.fill_level(), 0.0)
	assert_true(brew.start_fill(), "redo")


func test_steam_stopped_in_range_makes_steamed_milk() -> void:
	_milk_settings()
	var brew := EspressoBrew.new(_settings, _menu, true)
	_filled(brew)
	assert_eq(brew.temperature(), _settings.milk_start_celsius, "fresh milk is cold")
	assert_true(brew.start_steam())
	assert_false(brew.can_drag_jug(), "the jug stays under the wand while steaming")
	brew.advance(1.0)
	assert_almost_eq(brew.temperature(), _settings.milk_start_celsius + _settings.steam_rise_per_second, 0.001)
	assert_true(brew.stop_steam())
	assert_eq(brew.jug(), EspressoBrew.Milk.FILLED, "not hot enough: steam again")
	assert_true(brew.start_steam())
	brew.advance(_to_middle(_settings.steam_target_min_celsius, _settings.steam_target_max_celsius,
			brew.temperature(), _settings.steam_rise_per_second))
	assert_true(brew.stop_steam())
	assert_eq(brew.jug(), EspressoBrew.Milk.STEAMED)


func test_steam_overshoot_must_be_redone() -> void:
	_milk_settings()
	var brew := EspressoBrew.new(_settings, _menu, true)
	_filled(brew)
	brew.start_steam()
	assert_true(brew.advance((_settings.steam_target_max_celsius + 1.0 - _settings.milk_start_celsius)
			/ _settings.steam_rise_per_second), "the milk scalds by itself")
	assert_eq(brew.jug(), EspressoBrew.Milk.RUINED)
	assert_false(brew.is_overfilled(), "scalded, not overfilled")
	assert_false(brew.stop_steam())
	assert_true(brew.trash_jug())
	assert_eq(brew.temperature(), _settings.milk_start_celsius, "a fresh jug")
	_steamed(brew)


func test_pouring_onto_a_brewed_cup_makes_the_milk_drink() -> void:
	_milk_settings()
	var cappuccino_double := _drink(&"milky_double", 2, true)
	_menu.drinks.append(cappuccino_double)
	var brew := EspressoBrew.new(_settings, _menu, true)
	_steamed(brew)
	assert_false(brew.pour_milk(), "no brewed cup yet")
	for grinds: int in [1, 2]:
		var cup: EspressoBrew = _steamer_brewed(grinds)
		_steamed(cup)
		assert_true(cup.can_pour_milk())
		assert_true(cup.pour_milk())
		assert_true(cup.has_milk())
		assert_true(cup.is_art_pending(), "the latte art step opens")
		assert_eq(cup.jug(), EspressoBrew.Milk.EMPTY, "the jug was poured out")
		var result: EspressoBrew.Result = cup.result()
		assert_true(result.milk)
		assert_eq(result.drink, _milky if grinds == 1 else cappuccino_double)
		assert_false(cup.pour_milk(), "the cup has its milk")
		assert_true(cup.confirm_art())
		assert_false(cup.is_art_pending())
		assert_false(cup.confirm_art())
		assert_eq(cup.result().drink, result.drink, "the art is unscored")


func test_only_steamed_milk_can_be_poured() -> void:
	_milk_settings()
	var cup: EspressoBrew = _steamer_brewed(1)
	assert_eq(cup.jug(), EspressoBrew.Milk.EMPTY)
	assert_false(cup.pour_milk(), "an empty jug")
	_filled(cup)
	assert_false(cup.pour_milk(), "cold milk")
	assert_true(cup.start_steam())
	assert_false(cup.pour_milk(), "still steaming")
	cup.advance(1.0)
	assert_true(cup.stop_steam())
	assert_eq(cup.jug(), EspressoBrew.Milk.FILLED, "under-steamed")
	assert_false(cup.pour_milk(), "under-steamed milk")
	assert_true(cup.start_steam())
	cup.advance((_settings.steam_target_max_celsius + 1.0 - cup.temperature()) / _settings.steam_rise_per_second)
	assert_eq(cup.jug(), EspressoBrew.Milk.RUINED)
	assert_false(cup.pour_milk(), "scalded milk")
	assert_false(cup.has_milk())
	assert_true(cup.is_finished(), "the cup still waits for good milk")
	assert_true(cup.trash_jug())
	_steamed(cup)
	assert_true(cup.pour_milk(), "steamed milk pours")


func test_trash_jug_resets_only_the_milk() -> void:
	_milk_settings()
	var brew: EspressoBrew = _steamer_brewed(1)
	_steamed(brew)
	assert_true(brew.trash_jug())
	assert_eq(brew.jug(), EspressoBrew.Milk.EMPTY)
	assert_true(brew.is_finished(), "the cup is untouched")
	assert_eq(brew.result().drink, _single)
	assert_false(brew.trash_jug(), "nothing left in the jug")
	_steamed(brew)
	assert_true(brew.trash(), "the cup goes")
	assert_eq(brew.jug(), EspressoBrew.Milk.STEAMED, "the jug is untouched by the cup's trash")
	var milky: EspressoBrew = _steamer_brewed(1)
	_steamed(milky)
	milky.pour_milk()
	milky.trash()
	assert_false(milky.has_milk(), "the cup's milk goes with the cup")
	assert_false(milky.is_art_pending())


func test_without_the_steamer_there_is_no_milk() -> void:
	_milk_settings()
	var brew: EspressoBrew = _brewed(1)
	assert_false(brew.has_milk_steamer())
	assert_false(brew.start_fill())
	assert_false(brew.advance(10.0))
	assert_eq(brew.fill_level(), 0.0)
	assert_false(brew.start_steam())
	assert_false(brew.can_drag_jug())
	assert_false(brew.pour_milk())
	assert_false(brew.trash_jug())
	assert_eq(brew.jug(), EspressoBrew.Milk.EMPTY)
	assert_false(brew.result().milk)
	assert_eq(brew.result().drink, _single)
#endregion
