extends RoutedTest
## The spell book's recipe pages (PRD ingredient-discovery FR-4, bake-plan-slots FR-2): newly known recipes appear one at
## a time in price order, the rows around them make room, and closing the book at any point of it leaves nothing running.
## Recipes are made here (no ingredients: always covered), never read from data/.

const PANEL_SCENE: PackedScene = preload("res://features/bakery/planning_panel.tscn")

var _panel: PlanningPanel


func _recipe(id: StringName, price: int) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = id
	recipe.display_name = String(id)
	recipe.walk_in_price = price
	return recipe


## A book panel over [param prices] (recipe id -> price, in book order), with short appearances.
func _make_panel(prices: Dictionary[StringName, int]) -> PlanningPanel:
	# No tab or tour of its own: only the recipes appear.
	GameState.set_flag(BookTabs.TOUR_FLAG)
	GameState.book_last_reveal_day = GameState.day
	var book := RecipeBook.new()
	for id: StringName in prices:
		book.recipes.append(_recipe(id, prices[id]))
	_panel = PANEL_SCENE.instantiate() as PlanningPanel
	_panel.book = book
	_panel.appear_time = 0.0
	_panel.recipe_reveal_gap = 0.0
	host.add_child(_panel)
	_panel.hide()
	return _panel


func _until(done: Callable, seconds: float = 5.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if done.call():
			return true
		await get_tree().process_frame
	return false


func test_closing_the_book_mid_unfurl_leaves_no_appearance_running() -> void:
	_make_panel({&"a": 1, &"b": 2, &"c": 3})
	var reveal: TabReveal = _panel.get_node("%TabReveal") as TabReveal
	reveal.reveal_time = 0.3
	watch_signals(_panel)
	_panel.open()
	assert_true(await _until(reveal.is_revealing), "the first recipe unfurls")
	_panel.close()
	await wait_process_frames(3)
	assert_false(_panel.is_revealing_recipes(), "closed: nothing appears any more")
	_panel.open()
	assert_true(await _until(func() -> bool: return get_signal_emit_count(_panel, "appeared") > 0), "the rest appears on the next opening")
	await wait_process_frames(10)
	assert_false(_panel.is_revealing_recipes())
	assert_signal_emit_count(_panel, "appeared", 1, "one opening, one appeared")
	assert_signal_emit_count(_panel, "recipe_revealed", 2, "b and c, once each")


func test_after_the_first_few_the_rest_appears_together() -> void:
	_make_panel({&"a": 1, &"b": 2, &"c": 3, &"d": 4})
	_panel.recipe_reveals_one_by_one = 1
	(_panel.get_node("%TabReveal") as TabReveal).reveal_time = 0.05
	watch_signals(_panel)
	_panel.open()
	assert_true(await _until(func() -> bool: return get_signal_emit_count(_panel, "appeared") > 0), "the book finishes opening")
	assert_signal_emit_count(_panel, "recipe_revealed", 4, "every new recipe once")
	assert_eq(RecipeDiscovery.due(_panel.book.recipes_by_price()).size(), 0, "nothing is left for the next opening")
	for row: RecipeRow in _panel.rows:
		assert_eq(row.presence, 1.0, "%s stands plainly in its place" % row.recipe.id)


## Marks every recipe of [param ids] as shown and looked at.
func _know(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		GameState.recipes_seen[id] = true


func _page_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for row: RecipeRow in _panel.rows:
		if row.is_visible_in_tree():
			ids.append(row.recipe.id)
	return ids


func test_a_recipe_between_others_waits_until_they_made_room() -> void:
	_make_panel({&"dear": 9, &"cheap": 1, &"middle": 5})
	_know([&"dear", &"cheap"])
	var slide: RowSlide = _panel.get_node("%RowSlide") as RowSlide
	var reveal: TabReveal = _panel.get_node("%TabReveal") as TabReveal
	reveal.reveal_time = 0.2
	watch_signals(_panel)
	_panel.open()
	var dear: RecipeRow = _panel.get_row(&"dear")
	assert_true(await _until(func() -> bool: return dear.offset_transform_enabled), "the dearer row slides")
	assert_lt(dear.offset_transform_position.y, 0.0, "from its old place, above the new one")
	assert_false(_panel.get_row(&"cheap").offset_transform_enabled, "the cheaper row stays")
	assert_eq(_panel.get_row(&"middle").modulate.a, 0.0, "the gap is empty while they slide")
	_panel.call(&"_refresh")
	assert_eq(_panel.get_row(&"middle").modulate.a, 0.0, "a plan change does not fill it")
	assert_false(reveal.is_revealing())
	assert_true(_panel.is_revealing_recipes())
	assert_signal_not_emitted(_panel, "appeared", "a tour waits for it")
	assert_true(await _until(reveal.is_revealing), "then it unfurls")
	assert_false(slide.is_playing())
	assert_eq(dear.offset_transform_position, Vector2.ZERO)
	assert_eq(_page_ids(), [&"cheap", &"middle", &"dear"] as Array[StringName])
	assert_true(await _until(func() -> bool: return not _panel.is_revealing_recipes()))
	assert_signal_emit_count(_panel, "appeared", 1)


func test_a_full_page_hands_its_bottom_row_to_the_next_page() -> void:
	_make_panel({&"r1": 1, &"r2": 2, &"r4": 4, &"r5": 5, &"r3": 3})
	_panel.recipes_per_page = 4
	_know([&"r1", &"r2", &"r4", &"r5"])
	(_panel.get_node("%TabReveal") as TabReveal).reveal_time = 0.2
	_panel.open()
	var bottom: RecipeRow = _panel.get_row(&"r5")
	assert_true(await _until(func() -> bool: return bottom.presence < 0.9), "the bottom row fades")
	assert_eq(_page_ids(), [&"r1", &"r2", &"r4", &"r5"] as Array[StringName], "in its old place")
	assert_true(await _until(func() -> bool: return not _panel.is_revealing_recipes()))
	assert_eq(_page_ids(), [&"r1", &"r2", &"r3", &"r4"] as Array[StringName])
	_panel.turn_page(1)
	assert_eq(_page_ids(), [&"r5"] as Array[StringName])
	assert_eq(bottom.presence, 1.0, "fully there on the next page")


func test_closing_or_turning_the_page_mid_slide_puts_every_row_in_its_place() -> void:
	_make_panel({&"r1": 1, &"r2": 2, &"r4": 4, &"r5": 5, &"r3": 3})
	_panel.recipes_per_page = 4
	var slide: RowSlide = _panel.get_node("%RowSlide") as RowSlide
	(_panel.get_node("%TabReveal") as TabReveal).reveal_time = 0.2
	watch_signals(_panel)
	for leave: Callable in [_panel.close, _panel.turn_page.bind(1)] as Array[Callable]:
		for step: String in ["fade", "slide"]:
			GameState.recipes_seen.clear()
			_know([&"r1", &"r2", &"r4", &"r5"])
			_panel.open()
			var sliding: bool = step == "slide"
			assert_true(await _until(func() -> bool:
				return slide.is_playing() and _panel.get_row(&"r4").offset_transform_enabled == sliding), step)
			leave.call()
			assert_true(await _until(func() -> bool: return not _panel.is_revealing_recipes()), "%s: it ends" % step)
			assert_false(slide.is_playing())
			for row: RecipeRow in _panel.rows:
				assert_eq(row.presence, 1.0)
				assert_eq(row.offset_transform_position, Vector2.ZERO)
				assert_eq(row.scale, Vector2.ONE)
			_panel.close()
			_panel.open()
			assert_eq(_page_ids(), [&"r1", &"r2", &"r3", &"r4"] as Array[StringName], "%s: shown on the next opening" % step)
			assert_true(_panel.get_row(&"r3").is_new(), "still marked new")
			_panel.close()
