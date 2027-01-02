extends PlaythroughTest
## Going home through the small pentagram where the witch arrives ([WayHome]), in the real run: it asks first, a no or a
## save changes nothing, a yes takes her home with everything.

const SEED := 11


func before_each() -> void:
	await super.before_each()
	# The real starter deck: cards made in memory have no file, so a run holding them cannot be saved.
	GameState.set_deck((load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards())
	GameState.set_flag(WAY_HOME_LINE, false)


## A run that has gathered everything in the first room, beaten its guard and gone on to the second.
func _second_room() -> DungeonRun:
	var dungeon: DungeonRun = await enter_dungeon_on(SEED)
	assert_null(dungeon.get_world().get_way_home(), "none in the first room")
	assert_false(GameState.get_flag(WAY_HOME_LINE), "and no line about it")
	harvest_all(dungeon)
	await take_door(dungeon, 0)
	return dungeon


func _tap_interact() -> void:
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	await wait_physics_frames(2)


func test_the_key_asks_first_and_yes_goes_home_with_everything() -> void:
	watch_signals(EventBus)
	var dungeon: DungeonRun = await _second_room()
	var world: RoomWorld = dungeon.get_world()
	assert_not_null(world.get_way_home(), "one where she arrives in the second room")
	assert_true(GameState.get_flag(WAY_HOME_LINE), "Obi has a line about the first one")
	harvest_all(dungeon)
	await fight(dungeon, guard_for(world, 0), true)
	var run: RunState = dungeon.get_run()
	var kept: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	assert_false(run.gained.is_empty(), "she brings something")
	await wait_process_frames(2) # the combat overlay is gone
	world.teleport_witch(world.get_way_home().global_position)
	skip_grace(dungeon)
	await wait_physics_frames(4)
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "standing on it does nothing")
	assert_eq(world.get_interaction(), "go home")
	await _tap_interact()
	assert_eq(dungeon.get_state(), DungeonRun.State.ASK_HOME)
	assert_true(dungeon.get_way_home_panel().visible)
	assert_false(run.ended, "nothing happens before the answer")
	dungeon.get_way_home_panel().decline()
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "she stays")
	await wait_physics_frames(2)
	await _tap_interact()
	dungeon.get_way_home_panel().confirm()
	assert_eq(dungeon.get_state(), DungeonRun.State.SUMMARY)
	assert_true(run.ended)
	assert_false(run.won, "no boss was beaten")
	assert_false(GameMenu.has_scene_action(dungeon.abandon_text), "nothing left to abandon")
	assert_eq(StringName(dungeon._save_provider().get(SaveScenes.KEY_CONTINUE_AS, &"")), &"bakery", "Continue leads home")
	press(dungeon, "ReturnButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_eq(GameState.ingredients, kept, "everything came home")
	assert_true(GameState.door_used_today, "today's expedition is used up")
	assert_signal_emit_count(EventBus, "run_ended", 1)
	for flag: StringName in [&"first_defeat_seen", &"first_abandon_seen"]:
		assert_false(GameState.get_flag(flag), "neither a defeat nor an abandoned run")


func test_a_press_held_since_before_she_arrived_does_not_count() -> void:
	var dungeon: DungeonRun = await _second_room()
	Input.action_press(&"interact")
	dungeon.get_world().set_exploring(true)
	skip_grace(dungeon)
	await wait_physics_frames(4)
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)
	Input.action_release(&"interact")


func test_a_fight_or_the_grace_leaves_no_way_home() -> void:
	var dungeon: DungeonRun = await _second_room()
	var world: RoomWorld = dungeon.get_world()
	world.get_rules().start_grace()
	assert_false(world.use_way_home(), "not right after arriving")
	var scene: CombatScene = await start_fight(dungeon, guard_for(world, 0))
	assert_false(world.use_way_home(), "not in a fight")
	assert_false(dungeon.get_way_home_panel().visible)
	scene.finish(true)


func test_a_save_while_it_asks_and_the_pause_menu_keep_the_run() -> void:
	var dungeon: DungeonRun = await _second_room()
	harvest_all(dungeon)
	var kept: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	skip_grace(dungeon)
	assert_true(dungeon.get_world().use_way_home())
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dungeon._save_provider()))
	assert_false(saved.has(SaveScenes.KEY_CONTINUE_AS), "the run goes on")
	assert_eq(SaveScenes.validate_resume(&"dungeon", saved), "")
	GameMenu.open()
	assert_false(dungeon.get_way_home_panel().visible, "the menu closes the question")
	GameMenu.close()
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)
	var node: StringName = dungeon.get_run().current_node_id
	var resumed: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved}) as DungeonRun
	await wait_for_state(resumed, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_eq(resumed.get_run().current_node_id, node)
	assert_not_null(resumed.get_world().get_way_home(), "it is there again after Continue")
	assert_false(resumed.get_way_home_panel().visible)
	assert_eq(GameState.ingredients, kept)
	skip_grace(resumed)
	assert_true(resumed.get_world().use_way_home())
	assert_true(resumed.abandon(), "the run can still be abandoned")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_false(GameState.door_used_today, "and then it never happened")
