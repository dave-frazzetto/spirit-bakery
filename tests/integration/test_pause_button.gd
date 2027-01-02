extends RoutedTest
## The pause button stands at the same place in every scene with the game menu, and nothing to read or press is under it
## or under the save cauldron below it.


func _payloads() -> Dictionary[StringName, Dictionary]:
	return {
		&"bakery": {}, &"shop_front": {}, &"intro": {}, &"first_pastry_story": {}, &"pastry_time": {}, &"prologue": {},
		&"dungeon": {DungeonRun.KEY_MAP_SEED: 7}, &"combat_test": {},
		&"bring_home": {},
	}


func test_same_place_everywhere_with_nothing_under_it() -> void:
	# Lines and tours stay up, so their boxes and Skip buttons are checked too.
	see_shop_onboarding()
	var place := Rect2()
	for id: StringName in _payloads():
		await route(id, _payloads()[id])
		await wait_process_frames(5)
		if SceneRouter.current_scene_id != id:
			continue
		var button: PauseButton = GameMenu.pause_button()
		assert_true(button.visible, "%s has it" % id)
		if not place.has_area():
			place = button.get_global_rect()
		assert_eq(button.get_global_rect(), place, "same place in %s" % id)
		assert_eq(place.size, PauseButton.SIZE)
		_assert_free(SceneRouter.current_scene_node, place, str(id))
		_assert_free(SceneRouter.current_scene_node, _save_icon(), str(id), "the save cauldron")


func test_the_spell_book_leaves_it_free() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	var bakery: Node = await route(&"bakery")
	bakery.call(&"open_table")
	await wait_process_frames(10)
	_assert_free(bakery, GameMenu.pause_button().get_global_rect(), "spell book")
	_assert_free(bakery, _save_icon(), "spell book", "the save cauldron")


func test_the_espresso_demo_leaves_it_free() -> void:
	see_shop_onboarding()
	var shop: ShopFront = await route(&"shop_front") as ShopFront
	var game: EspressoGame = shop.get_espresso()
	game.open(DayCycle.bakery_settings(), DayCycle.drink_menu(), true)
	game.play_tour([EspressoTourPlan.Part.ESPRESSO])
	await wait_process_frames(5)
	assert_true(game.is_tour_playing(), "the demo and its Skip button are up")
	# In touch mode a press counts in a larger area than the drawing.
	InputMode.set_touch(true)
	var button: PauseButton = GameMenu.pause_button()
	var tap: Rect2 = button.get_global_transform() * button.tap_rect()
	_assert_free(game, tap, "espresso demo")
	InputMode.set_touch(false)
	game.skip_tour()
	game.close_without_drink()


func test_the_save_cauldron_covers_nothing_in_touch_mode() -> void:
	InputMode.set_touch(true)
	var run: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_MAP_SEED: 7}) as DungeonRun
	run.get_hud().set_interaction("gather")
	await wait_process_frames(5)
	_assert_free(run, _save_icon(), "dungeon, touch", "the save cauldron")
	var button: PauseButton = GameMenu.pause_button()
	var tap: Rect2 = button.get_global_transform() * button.tap_rect()
	assert_false(tap.intersects(_save_icon()), "it stands clear of the pause button's tap area")
	InputMode.set_touch(false)


func test_it_opens_and_closes_the_menu() -> void:
	await route(&"bakery")
	var button: PauseButton = GameMenu.pause_button()
	button.pressed.emit()
	assert_true(GameMenu.is_open())
	assert_true(button.visible, "it stays where it is while the menu is open")
	GameMenu.open_settings()
	button.pressed.emit()
	assert_false(GameMenu.is_open() or GameMenu.is_settings_open() or get_tree().paused, "one press leaves the settings too")
	GameMenu.open()
	GameMenu.open_debug()
	assert_false(button.visible, "the debug menu has its own way back")
	GameMenu.close_debug()
	assert_true(button.visible)
	GameMenu.close()
	await route(&"main_menu")
	assert_false(button.visible, "the main menu has none")


func _save_icon() -> Rect2:
	return (SaveIndicator.get_node(^"%Root") as Control).get_global_rect()


## Fails for every visible button, text, bar or icon whose area reaches under [param place] ([param what] stands there).
func _assert_free(root: Node, place: Rect2, where: String, what: String = "the pause button") -> void:
	for node: Node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		if not (control is BaseButton or control is Label or control is RichTextLabel or control is Range or control is PanelContainer):
			continue
		var rect: Rect2 = control.get_global_rect()
		if control is Label and (control as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			# A centred title spans the screen; only its words count.
			var width: float = minf(control.get_minimum_size().x, rect.size.x)
			rect = Rect2(rect.get_center().x - width * 0.5, rect.position.y, width, rect.size.y)
		assert_false(rect.intersects(place), "%s: %s is under %s" % [where, root.get_path_to(control), what])
