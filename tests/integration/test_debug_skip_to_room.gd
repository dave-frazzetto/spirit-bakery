extends PlaythroughTest
## The debug menu's "Skip to first generated room" and "New run at" buttons: a new game with the intro seen, then a
## dungeon run that starts past the edge of the abyss, in the first stitched room or a room of the asked level.


func _assert_in_first_generated_room(dungeon: DungeonRun) -> void:
	assert_not_null(dungeon, "the dungeon opens")
	if dungeon == null:
		return
	var run: RunState = dungeon.get_run()
	var node: MapNodeData = run.get_current_node()
	assert_not_null(node.recipe, "the room is stitched")
	assert_true(run.visited.has(&"n0_edge"), "the edge of the abyss counts as passed")
	assert_ne(node.id, &"n0_edge")
	assert_gte(dungeon.get_room_seed(), 0, "a generated room is on screen")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "ready to explore")
	var edge: MapNodeData = run.map.get_node_data(&"n0_edge")
	assert_true(edge.next.has(node.id), "it is a room the edge leads to")


func test_the_payload_key_starts_a_run_in_the_first_generated_room() -> void:
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	var dungeon: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SceneRouter.KEY_SKIP_TO_GENERATED: true}) as DungeonRun
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	_assert_in_first_generated_room(dungeon)


func test_a_normal_run_still_starts_at_the_edge() -> void:
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	var dungeon: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true}) as DungeonRun
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_eq(dungeon.get_run().current_node_id, &"n0_edge", "the door starts at the edge of the abyss")
	assert_eq(dungeon.get_room_seed(), -1, "the edge room is hand-made")


func test_the_debug_button_skips_the_intro_and_the_edge() -> void:
	var menu: Node = await route(&"debug_menu")
	assert_not_null(menu, "the debug menu opens")
	var button: Button = menu.get_node("%SkipToRoomButton") as Button
	assert_not_null(button, "it has the skip button")
	button.pressed.emit()
	var dungeon: DungeonRun = await wait_for_scene(&"dungeon") as DungeonRun
	dungeon.instant = true
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_true(GameState.get_flag(&"intro_seen"), "the intro counts as seen")
	assert_true(GameState.door_used_today, "the run is the day's expedition")
	_assert_in_first_generated_room(dungeon)


func test_each_start_at_button_lands_on_a_room_of_its_level() -> void:
	for target: Array in preload("res://features/debug_menu/debug_menu.gd").START_AT:
		var level: int = target[1]
		var menu: Node = await route(&"debug_menu")
		var button: Button = menu.get_node_or_null("%%StartAtLevel%d" % level) as Button
		assert_not_null(button, "a button for level %d" % level)
		if button == null:
			continue
		button.pressed.emit()
		var dungeon: DungeonRun = await wait_for_scene(&"dungeon") as DungeonRun
		dungeon.instant = true
		await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
		var node: MapNodeData = dungeon.get_run().get_current_node()
		assert_eq(node.level, level, "%s starts on its level" % target[0])
		assert_gte(dungeon.get_room_seed(), 0, "a generated room is on screen")
