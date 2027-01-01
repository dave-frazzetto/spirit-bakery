extends RoutedTest
## The pause button stands at the same place in every scene with the game menu, and nothing to read or press is under it.


func _payloads() -> Dictionary[StringName, Dictionary]:
	return {
		&"bakery": {}, &"shop_front": {}, &"intro": {}, &"first_pastry_story": {}, &"pastry_time": {}, &"prologue": {},
		&"dungeon": {DungeonRun.KEY_MAP_SEED: 7}, &"combat_test": {},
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


func test_the_spell_book_leaves_it_free() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	var bakery: Node = await route(&"bakery")
	bakery.call(&"open_table")
	await wait_process_frames(10)
	_assert_free(bakery, GameMenu.pause_button().get_global_rect(), "spell book")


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


## Fails for every visible button, text, bar or icon whose area reaches under [param place].
func _assert_free(root: Node, place: Rect2, where: String) -> void:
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
		assert_false(rect.intersects(place), "%s: %s is under the pause button" % [where, root.get_path_to(control)])
