extends GutTest
## GameState save round trip: to_dict -> JSON -> from_dict, and the strict refusals. In-memory recipes, drinks,
## upgrades and familiars; the deck uses real card files found by scanning data/cards (nothing pinned to their values).

var _recipe: RecipeData
var _ingredient: IngredientData
var _cards: Array[CardData] = []


func before_each() -> void:
	_ingredient = IngredientData.new()
	_ingredient.id = &"test_flour"
	_recipe = RecipeData.new()
	_recipe.id = &"test_bun"
	var book := RecipeBook.new()
	book.recipes = [_recipe] as Array[RecipeData]
	book.ingredients = [_ingredient] as Array[IngredientData]
	DayCycle.book_override = book
	var drink := DrinkData.new()
	drink.id = &"test_espresso"
	var menu := DrinkMenu.new()
	menu.drinks = [drink] as Array[DrinkData]
	DayCycle.drink_menu_override = menu
	var upgrade := BakeryUpgrade.new()
	upgrade.id = &"test_upgrade"
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [upgrade] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = catalog
	var star := StarData.new()
	star.id = &"test_star"
	star.max_rank = 3
	var chart := StarChartData.new()
	chart.root_star = &"test_star"
	chart.stars = [star] as Array[StarData]
	chart.cap_fraction = 1.0
	var familiar := FamiliarData.new()
	familiar.id = &"test_familiar"
	familiar.star_chart = chart
	var roster := FamiliarRoster.new()
	roster.familiars = [familiar] as Array[FamiliarData]
	FamiliarModifiers.roster_override = roster
	GameState.start_new_game()
	GameState.familiars = {}
	_cards = _two_real_cards()


func after_each() -> void:
	DayCycle.reset_overrides()
	BakeryModifiers.reset_overrides()
	FamiliarModifiers.reset_overrides()
	GameState.start_new_game()


func _two_real_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in DirAccess.get_files_at("res://data/cards"):
		if file.ends_with(".tres") and out.size() < 2:
			var card: CardData = load("res://data/cards/%s" % file) as CardData
			if card != null and card.is_active():
				out.append(card)
	return out


func _populate() -> void:
	GameState.day = 4
	GameState.book_last_reveal_day = 3
	GameState.obols = 77
	GameState.popularity = 22
	GameState.max_health = 31
	GameState.carry_home_kinds = 5
	GameState.world_seed = 123456
	GameState.ingredients = {&"test_flour": 3} as Dictionary[StringName, int]
	GameState.crafted_goods = {&"test_bun": 2} as Dictionary[StringName, int]
	GameState.jinxed_goods = {&"test_bun": 5} as Dictionary[StringName, int]
	GameState.compost = {&"test_flour": 1, &"test_bun": 4} as Dictionary[StringName, int]
	GameState.deck = _cards.duplicate()
	GameState.familiars = {&"test_familiar": 2} as Dictionary[StringName, int]
	GameState.set_star_ranks(&"test_familiar", {&"test_star": 2} as Dictionary[StringName, int])
	GameState.set_stars_bought(&"test_familiar", 3)
	GameState.bakery_upgrades = [&"test_upgrade"] as Array[StringName]
	GameState.set_flag(&"intro_seen")
	GameState.shift_locked = true
	GameState.door_used_today = true
	GameState.shop_open = true
	GameState.shop_session_done_today = true
	var entry := ShopCustomer.new()
	entry.kind = ShopCustomer.Kind.GUEST
	entry.customer_name = "Mo"
	entry.customer_color = Color(0.2, 0.4, 0.6)
	entry.recipe_id = &"test_bun"
	entry.quantity = 1
	entry.obols = 15
	entry.success = true
	entry.popularity_delta = 2
	entry.taken_id = &"test_bun"
	entry.taken = 1
	entry.jinxed = true
	GameState.shop_log = [entry] as Array[ShopCustomer]
	var summary := DaySummary.new()
	summary.day = 3
	summary.shop_opened = true
	summary.customers = [entry] as Array[ShopCustomer]
	summary.leftovers = {&"test_bun": 1} as Dictionary[StringName, int]
	summary.obols_earned = 15
	summary.popularity_after = 20
	summary.garden_gained = {&"test_flour": 2} as Dictionary[StringName, int]
	GameState.last_day_summary = summary


## to_dict through a real JSON text, as the save file does.
func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data)) as Dictionary


func test_round_trip_restores_every_field() -> void:
	assert_eq(_cards.size(), 2, "needs two card files in data/cards")
	_populate()
	var saved: Dictionary = _through_json(GameState.to_dict())
	GameState.start_new_game()
	assert_eq(GameState.from_dict(saved), "")
	assert_eq(GameState.day, 4)
	assert_eq(GameState.book_last_reveal_day, 3)
	assert_eq(GameState.obols, 77)
	assert_eq(GameState.popularity, Popularity.clamp_value(22))
	assert_eq(GameState.max_health, 31)
	assert_eq(GameState.carry_home_kinds, 5)
	assert_eq(GameState.world_seed, 123456)
	assert_eq(GameState.get_ingredient_count(&"test_flour"), 3)
	assert_eq(GameState.get_crafted_count(&"test_bun"), 2)
	assert_eq(GameState.get_jinxed_count(&"test_bun"), 5)
	assert_eq(GameState.get_compost_count(&"test_bun"), 4)
	assert_eq(GameState.deck, _cards)
	assert_eq(GameState.familiars[&"test_familiar"], 2)
	assert_eq(GameState.get_star_ranks(&"test_familiar"), {&"test_star": 2} as Dictionary[StringName, int])
	assert_eq(GameState.get_stars_bought(&"test_familiar"), 3)
	assert_eq(GameState.bakery_upgrades, [&"test_upgrade"] as Array[StringName])
	assert_true(GameState.get_flag(&"intro_seen"))
	assert_true(GameState.shift_locked)
	assert_true(GameState.door_used_today)
	assert_true(GameState.shop_open)
	assert_true(GameState.shop_session_done_today)
	assert_eq(GameState.shop_log.size(), 1)
	assert_eq(GameState.shop_log[0].obols, 15)
	assert_eq(GameState.shop_log[0].popularity_delta, 2)
	assert_eq(GameState.shop_log[0].taken_id, &"test_bun")
	assert_true(GameState.shop_log[0].jinxed)
	assert_eq(GameState.last_day_summary.day, 3)
	assert_eq(GameState.last_day_summary.customers.size(), 1)
	assert_eq(GameState.last_day_summary.leftovers[&"test_bun"], 1)
	assert_eq(GameState.last_day_summary.garden_gained[&"test_flour"], 2)


func test_null_summary_round_trips() -> void:
	GameState.last_day_summary = null
	var saved: Dictionary = _through_json(GameState.to_dict())
	assert_eq(GameState.from_dict(saved), "")
	assert_null(GameState.last_day_summary)


func test_load_clears_session_only_fields() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	GameState.pending_shift = ShiftPlan.new()
	GameState.last_shift_result = ShiftResult.new()
	assert_eq(GameState.from_dict(saved), "")
	assert_null(GameState.pending_shift)
	assert_null(GameState.last_shift_result)


func test_load_emits_the_change_signals() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	watch_signals(EventBus)
	GameState.from_dict(saved)
	assert_signal_emitted(EventBus, "ingredients_changed")
	assert_signal_emitted(EventBus, "deck_changed")
	assert_signal_emitted(EventBus, "bakery_upgrades_changed")


func _assert_refused_and_untouched(saved: Dictionary, label: String) -> void:
	GameState.obols = 5
	GameState.day = 9
	var reason: String = GameState.from_dict(saved)
	assert_ne(reason, "", label)
	assert_eq(GameState.obols, 5, "%s: obols untouched" % label)
	assert_eq(GameState.day, 9, "%s: day untouched" % label)


func test_unknown_card_path_is_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["deck"] = ["res://data/cards/no_such_card.tres"]
	_assert_refused_and_untouched(saved, "card")


func test_unknown_recipe_in_the_shop_log_is_refused() -> void:
	_populate()
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["shop_log"][0]["recipe_id"] = "gone"
	_assert_refused_and_untouched(saved, "recipe")


func test_unknown_ingredient_is_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["ingredients"] = {"gone": 1}
	_assert_refused_and_untouched(saved, "ingredient")


func test_unknown_upgrade_is_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["bakery_upgrades"] = ["gone"]
	_assert_refused_and_untouched(saved, "upgrade")


func test_unknown_familiar_is_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["familiar_stars"] = {"gone": {}}
	_assert_refused_and_untouched(saved, "familiar")


func test_a_star_taken_off_the_chart_is_dropped_and_its_ranks_return_unspent() -> void:
	_populate()
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["familiar_stars"] = {"test_familiar": {"test_star": 1, "gone": 2}}
	assert_eq(GameState.from_dict(saved), "", "the save loads")
	assert_eq(GameState.get_star_ranks(&"test_familiar"), {&"test_star": 1} as Dictionary[StringName, int])
	assert_eq(GameState.get_stars_bought(&"test_familiar"), 3, "the stars bought are kept")


func test_stars_bought_past_a_shrunk_chart_s_cap_are_clamped_on_load() -> void:
	_populate()
	var cap: int = StarChart.chart_of(&"test_familiar").star_cap()
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["familiar_stars"] = {"test_familiar": {"test_star": 1}}
	saved["familiar_stars_bought"] = {"test_familiar": cap + 5}
	assert_eq(GameState.from_dict(saved), "", "the save loads")
	assert_eq(GameState.get_stars_bought(&"test_familiar"), maxi(cap, 1))


func test_an_owned_inactive_upgrade_is_dropped_on_load() -> void:
	var hidden := BakeryUpgrade.new()
	hidden.id = &"test_hidden"
	hidden.active = false
	BakeryModifiers.catalog_override.upgrades.append(hidden)
	_populate()
	GameState.bakery_upgrades = [&"test_upgrade", &"test_hidden"] as Array[StringName]
	var saved: Dictionary = _through_json(GameState.to_dict())
	assert_eq(GameState.from_dict(saved), "", "the save loads")
	assert_eq(GameState.bakery_upgrades, [&"test_upgrade"] as Array[StringName])


func test_bad_star_ranks_are_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["familiar_stars"] = {"test_familiar": {"test_star": 0}}
	_assert_refused_and_untouched(saved, "rank 0")
	saved["familiar_stars"] = {"test_familiar": {"test_star": 4}}
	_assert_refused_and_untouched(saved, "rank above max")
	saved["familiar_stars"] = {"test_familiar": {"test_star": 3}}
	saved["familiar_stars_bought"] = {"test_familiar": 2}
	_assert_refused_and_untouched(saved, "more spent than bought")


func test_missing_key_is_refused() -> void:
	for key: String in ["day", "deck", "shop_log", "last_day_summary", "story_flags", "book_last_reveal_day"]:
		var saved: Dictionary = _through_json(GameState.to_dict())
		saved.erase(key)
		_assert_refused_and_untouched(saved, key)


func test_wrong_type_is_refused() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["obols"] = "lots"
	_assert_refused_and_untouched(saved, "obols")


func test_discovery_round_trips() -> void:
	GameState.add_ingredients({&"test_flour": 1} as Dictionary[StringName, int])
	RecipeDiscovery.announce(&"test_bun")
	var saved: Dictionary = _through_json(GameState.to_dict())
	GameState.start_new_game()
	assert_eq(GameState.from_dict(saved), "")
	assert_eq(GameState.discovered_ingredients, [&"test_flour"] as Array[StringName])
	assert_true(RecipeDiscovery.is_new(&"test_bun"), "announced, not looked at yet")


func test_a_save_from_before_discovery_has_everything_discovered_and_seen() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved.erase("discovered_ingredients")
	saved.erase("recipes_seen")
	GameState.start_new_game()
	assert_eq(GameState.from_dict(saved), "")
	assert_true(GameState.is_ingredient_discovered(&"test_flour"))
	assert_true(RecipeDiscovery.is_shown(_recipe))
	assert_false(RecipeDiscovery.is_new(&"test_bun"))
	assert_true(RecipeDiscovery.due(DayCycle.book().recipes).is_empty(), "nothing animates on an old save")


func test_unknown_discovered_ids_are_dropped_quietly() -> void:
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved["discovered_ingredients"] = ["test_flour", "gone_ingredient"]
	saved["recipes_seen"] = {"test_bun": true, "gone_recipe": false}
	GameState.start_new_game()
	assert_eq(GameState.from_dict(saved), "")
	assert_eq(GameState.discovered_ingredients, [&"test_flour"] as Array[StringName])
	assert_eq(GameState.recipes_seen, {&"test_bun": true} as Dictionary[StringName, bool])


func test_a_save_from_before_jinxed_pastries_loads_with_none() -> void:
	GameState.jinxed_goods = {&"test_bun": 2} as Dictionary[StringName, int]
	var saved: Dictionary = _through_json(GameState.to_dict())
	saved.erase("jinxed_goods")
	GameState.start_new_game()
	assert_eq(GameState.from_dict(saved), "")
	assert_true(GameState.jinxed_goods.is_empty())
