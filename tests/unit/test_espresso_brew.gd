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
