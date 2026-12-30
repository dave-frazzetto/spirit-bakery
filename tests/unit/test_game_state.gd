extends GutTest
## GameState plain-data API.


func before_each() -> void:
	GameState.start_new_game()


func test_new_game_resets_inventory_and_flags() -> void:
	GameState.add_ingredient(&"ghostwheat", 3)
	GameState.set_flag(&"intro_seen")
	GameState.start_new_game()
	assert_eq(GameState.get_ingredient_count(&"ghostwheat"), 0)
	assert_false(GameState.get_flag(&"intro_seen"))
	assert_eq(GameState.max_health, 40)


func test_total_ingredient_count_sums_every_unit() -> void:
	var before: int = GameState.total_ingredient_count()
	GameState.add_ingredients({&"ghostwheat": 2, &"cobweb_sugar": 3} as Dictionary[StringName, int])
	assert_eq(GameState.total_ingredient_count(), before + 5)
	GameState.remove_ingredient(&"ghostwheat", 2)
	assert_eq(GameState.total_ingredient_count(), before + 3)


func test_remove_ingredients_is_atomic() -> void:
	GameState.add_ingredients({&"ghostwheat": 2, &"cobweb_sugar": 1} as Dictionary[StringName, int])
	var ok: bool = GameState.remove_ingredients({&"ghostwheat": 2, &"larva_milk": 1} as Dictionary[StringName, int])
	assert_false(ok)
	assert_eq(GameState.get_ingredient_count(&"ghostwheat"), 2, "nothing removed on failure")
	ok = GameState.remove_ingredients({&"ghostwheat": 2, &"cobweb_sugar": 1} as Dictionary[StringName, int])
	assert_true(ok)
	assert_eq(GameState.get_ingredient_count(&"ghostwheat"), 0)
	assert_false(GameState.ingredients.has(&"ghostwheat"), "empty entries are erased")


func test_crafted_goods_and_signal() -> void:
	watch_signals(EventBus)
	GameState.add_crafted_good(&"plain_bun")
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 1)
	assert_signal_emitted(EventBus, "crafted_goods_changed")


func test_to_dict_is_plain_data() -> void:
	var d: Dictionary = GameState.to_dict()
	for key: String in ["day", "obols", "ingredients", "crafted_goods", "deck", "max_health", "familiars", "story_flags"]:
		assert_true(d.has(key), "has %s" % key)
