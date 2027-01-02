extends PlaythroughTest
## Stage 5: a lost run and a second run after returning home, through the real scenes.
## The run walks door 0 until a room has something to gather, harvests it,
## then its first door guard is forced lost through the combat overlay's finish(false), so the test does not
## depend on balance.

var played: Array[StringName] = []


func before_each() -> void:
	await super.before_each()
	played = []
	DialogueManager.timeline_started.connect(_on_timeline_started)


func after_each() -> void:
	DialogueManager.timeline_started.disconnect(_on_timeline_started)
	await super.after_each()


func _on_timeline_started(timeline: StringName) -> void:
	played.append(timeline)


## Walks door 0 to the first room with something to gather, harvests it, loses to its first door guard;
## returns the bakery and what was gathered.
func _lose_first_fight(bakery: Node) -> Array:
	var dungeon: DungeonRun = await enter_dungeon(bakery)
	var won_substance: int = 0
	while dungeon.get_world().get_gathering_spots().is_empty() and not dungeon.get_next_nodes().is_empty():
		won_substance += await take_door(dungeon, 0)
	var gathered: Dictionary[StringName, int] = harvest_all(dungeon)
	if won_substance > 0:
		var substance_id: StringName = (load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings).substance.id
		add_bundle(gathered, {substance_id: won_substance} as Dictionary[StringName, int])
	var guard: WorldEnemy = guard_for(dungeon.get_world(), 0)
	assert_not_null(guard, "the gathering room's first door is guarded")
	var home: Node = await fight(dungeon, guard, false)
	return [home, gathered]


func test_first_lost_run_plays_the_first_defeat_and_returns_to_the_bakery_with_the_deck_intact() -> void:
	watch_signals(EventBus)
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	GameState.shift_locked = true  # as after a night shift
	var bakery: Node = await route(&"bakery")
	var lost: Array = await _lose_first_fight(bakery)
	bakery = lost[0]
	assert_not_null(bakery, "the lost fight goes home")
	assert_true(GameState.shift_locked, "a lost run no longer unlocks the table (it unlocks the next day)")
	assert_true(GameState.door_used_today, "the door stays locked for the rest of the day")
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	await wait_process_frames(3)
	assert_eq(played.count(&"beat_defeat_first"), 1, "the first defeat has its own lines, once")
	assert_eq(played.count(&"obi_defeat"), 0, "and they replace Obi's usual defeat line")
	assert_eq(played.count(&"beat_bakery_after_defeat"), 1, "the beat goes on at home")
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
	assert_eq(GameState.deck, deck_before, "deck unchanged by a lost run")
	var gathered: Dictionary[StringName, int] = lost[1]
	assert_false(gathered.is_empty(), "the run found something to gather")
	var substance_id: StringName = (load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings).substance.id
	for id: StringName in gathered:
		var carried: bool = id == substance_id or gathered.size() - int(gathered.has(substance_id)) <= GameState.carry_home_kinds
		assert_eq(GameState.get_ingredient_count(id), gathered[id] if carried else 0, "%s" % id)


func test_second_run_after_returning_keeps_flags_and_does_not_replay_the_nudge() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	await pass_prologue()
	var bakery: Node = await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	assert_eq(played.count(&"obi_bakery_nudge"), 1)
	bakery = (await _lose_first_fight(bakery))[0]
	await wait_process_frames(3)
	assert_true(GameState.get_flag(&"intro_seen"), "intro flag kept")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"), "nudge flag kept")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "nudge not replayed after the lost run")
	assert_eq(played.count(&"intro"), 1)
	# Second run, the next day (one expedition per day): win it.
	bakery = await sleep_until_tomorrow()
	var before: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	var dungeon: DungeonRun = await enter_dungeon(bakery)
	var path: Array = dungeon.get_run().map.enumerate_paths()[0]
	var brought: Dictionary[StringName, int] = await walk_path(dungeon, path)
	bakery = await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	var expected: Dictionary[StringName, int] = before.duplicate()
	add_bundle(expected, brought)
	assert_eq(GameState.ingredients, expected, "second run brought its ingredients home")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "still no nudge replay after the second run")
	var edge: EncounterData = load("res://data/encounters/abyss_edge.tres") as EncounterData
	var edge_context: Dictionary = {StoryTriggers.RUN_MODE: StoryTriggers.MODE_RUN, StoryTriggers.ENCOUNTER: StoryTriggers.encounter_id(edge)}
	for line: StringName in story_timelines(StoryTriggers.FIGHT_STARTING, edge_context):
		assert_eq(played.count(line), 1, "the edge fight's intro %s plays once per game" % line)
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))


func test_abandoning_the_first_run_has_its_own_lines_and_glow_and_the_first_defeat_still_plays_in_full() -> void:
	var bakery: Node = await route(&"bakery")
	await wait_process_frames(3)
	# In the pantry before the run, enough for a recipe, so the book is not empty and the cauldron may glow.
	for amount: IngredientAmount in (load("res://data/recipes/plain_bun.tres") as RecipeData).ingredients:
		GameState.add_ingredient(amount.ingredient.id, amount.amount)
	var dungeon: DungeonRun = await enter_dungeon(bakery)
	# Abandoned while another beat is still playing: the flag must be set before the scene changes all the same.
	StoryDirector.fire(StoryTriggers.PLANNING_WITHOUT_INGREDIENTS)
	assert_true(StoryDirector.is_busy(), "a beat is playing")
	assert_true(dungeon.abandon())
	assert_true(GameState.get_flag(&"first_abandon_hint"), "announced at once")
	bakery = await wait_for_scene(&"bakery")
	await wait_process_frames(6)
	assert_eq(played.count(&"beat_bakery_after_abandon"), 1, "Obi speaks at home")
	assert_eq(played.count(&"beat_bakery_after_defeat"), 0, "not as after a defeat")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "the nudge is not said again")
	assert_true(bakery.cauldron().is_hint_on(), "the cauldron glows")
	bakery.open_table()
	assert_false(bakery.cauldron().is_hint_on(), "using it ends the glow")
	assert_false(GameState.get_flag(&"first_abandon_hint"), "for good")
	# The first real defeat, another day, is still the first defeat.
	bakery = await sleep_until_tomorrow()
	bakery = (await _lose_first_fight(bakery))[0]
	await wait_process_frames(6)
	assert_eq(played.count(&"beat_defeat_first"), 1, "the first defeat has its lines")
	assert_eq(played.count(&"beat_bakery_after_defeat"), 1, "and its bakery part")
	assert_eq(played.count(&"beat_bakery_after_abandon"), 1, "the abandon line is not repeated")
	assert_true(bakery.cauldron().is_hint_on(), "the cauldron glows again")
	# Abandoning later says nothing.
	bakery.open_table()
	bakery = await sleep_until_tomorrow()
	dungeon = await enter_dungeon(bakery)
	assert_true(dungeon.abandon())
	bakery = await wait_for_scene(&"bakery")
	await wait_process_frames(6)
	assert_eq(played.count(&"beat_bakery_after_abandon"), 1)
	assert_false(bakery.cauldron().is_hint_on(), "no glow for a later abandoned run")


func test_abandoning_after_the_cauldron_was_learned_says_nothing() -> void:
	GameState.set_flag(BookTabs.TOUR_FLAG)
	var dungeon: DungeonRun = await enter_dungeon(await route(&"bakery"))
	assert_true(dungeon.abandon())
	await wait_for_scene(&"bakery")
	await wait_process_frames(6)
	assert_eq(played.count(&"beat_bakery_after_abandon"), 0, "she already bakes: nothing to teach")
	assert_false(GameState.get_flag(&"first_abandon_hint"))


func _real_ids(count: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for ingredient: IngredientData in (load("res://data/recipe_book.tres") as RecipeBook).ingredients:
		if ingredient.spoils and out.size() < count:
			out.append(ingredient.id)
	return out


## A run that gathered two of each of [param kinds], with one of each in the pantry from before; its fight is then lost.
func _lose_with(kinds: Array[StringName]) -> DungeonRun:
	for id: StringName in kinds:
		GameState.add_ingredient(id, 1)
	var dungeon: DungeonRun = await enter_dungeon_on(7)
	for id: StringName in kinds:
		var press_gain: Dictionary[StringName, int] = {id: 2}
		GameState.add_ingredients(press_gain)
		dungeon.get_run().record_drops(press_gain)
	GameState.set_flag(&"first_defeat_seen")
	(await start_fight(dungeon, guard_for(dungeon.get_world(), 0))).finish(false)
	return dungeon


func test_a_lost_run_keeps_three_kinds_and_the_pantry_and_has_no_way_round() -> void:
	assert_gt(GameState.carry_home_kinds, 0)
	var kinds: Array[StringName] = _real_ids(GameState.carry_home_kinds + 2)
	var dungeon: DungeonRun = await _lose_with(kinds)
	# From the moment the fight is lost a save comes back to the choice, and the run cannot be undone any more.
	assert_eq(StringName(dungeon._save_provider().get(SaveScenes.KEY_CONTINUE_AS, &"")), &"bring_home")
	assert_false(dungeon.abandon(), "a lost run cannot be abandoned")
	assert_false(GameMenu.has_scene_action(dungeon.abandon_text))
	var screen: BringHomeScreen = await wait_for_bring_home()
	assert_eq(played.count(&"obi_bring_home"), 1, "Obi says what to do")
	assert_eq(screen.choice().picked_count(), 0)
	# Quit and Continue: the same choice again.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveScenes.snapshot()))
	assert_eq(saved["id"], "bring_home")
	assert_eq(SaveScenes.validate_resume(&"bring_home", saved["data"]), "")
	SceneRouter.goto(&"bring_home", {SaveScenes.KEY_RESUME: saved["data"]})
	await wait_process_frames(3)
	screen = await wait_for_bring_home()
	assert_eq(screen.choice().gathered.size(), kinds.size(), "nothing lost, nothing decided")
	assert_eq(GameState.get_ingredient_count(kinds[0]), 3)
	# Pick; "Actually..." goes back; Yes decides.
	screen.toggle(kinds[0])
	press(screen, "GoHomeButton")
	assert_string_contains(screen.confirm_panel().note_text(), str(GameState.carry_home_kinds - 1), "she could carry more")
	screen.confirm_panel().decline()
	assert_eq(SceneRouter.current_scene_id, &"bring_home")
	assert_not_null(await wait_for_home(kinds.slice(0, GameState.carry_home_kinds)))
	for i: int in kinds.size():
		assert_eq(GameState.get_ingredient_count(kinds[i]), 3 if i < GameState.carry_home_kinds else 1, "%s" % kinds[i])


func test_a_defeat_is_final_before_the_killing_blow_is_shown() -> void:
	GameState.set_flag(&"first_defeat_seen")
	var dungeon: DungeonRun = await enter_dungeon_on(7)
	var gain: Dictionary[StringName, int] = {_real_ids(1)[0]: 2}
	GameState.add_ingredients(gain)
	dungeon.get_run().record_drops(gain)
	var scene: CombatScene = await start_fight(dungeon, guard_for(dungeon.get_world(), 0))
	assert_eq(String(SaveScenes.snapshot()["id"]), "dungeon", "the fight is still open")
	assert_true(GameMenu.has_scene_action(dungeon.abandon_text))
	scene.set_instant(false)
	scene.get_engine().set_witch_health(0)
	scene._present(scene.get_engine().take_events())
	assert_not_null(dungeon.get_combat_overlay(), "the end still plays")
	assert_eq(String(SaveScenes.snapshot()["id"]), "bring_home")
	assert_false(GameMenu.has_scene_action(dungeon.abandon_text))
	assert_false(dungeon.abandon())
	scene.return_to_caller()
	assert_not_null(await wait_for_home())


func test_the_question_keeps_the_focus_and_the_picks() -> void:
	var kinds: Array[StringName] = _real_ids(GameState.carry_home_kinds)
	await _lose_with(kinds)
	var screen: BringHomeScreen = await wait_for_bring_home()
	press(screen, "GoHomeButton")
	var panel: ConfirmPanel = screen.confirm_panel()
	for action: StringName in [&"ui_focus_next", &"ui_focus_prev", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		for i: int in 3:
			var key := InputEventAction.new()
			key.action = action
			key.pressed = true
			get_viewport().push_input(key)
			assert_true(panel.is_ancestor_of(get_viewport().gui_get_focus_owner()), "%s stays in the question" % action)
	screen.toggle(kinds[0])
	assert_true(screen.choice().is_picked(kinds[0]), "no pick changes under the question")
	panel.decline()
	screen.toggle(kinds[0])
	assert_false(screen.choice().is_picked(kinds[0]), "after going back it does")


## The state GameState would save, without the lines that were heard.
func _saved_state() -> Dictionary:
	var state: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	state.erase("story_flags")
	return state


func test_an_abandoned_run_never_happened_also_after_continue() -> void:
	# Cards with files, so the run can be saved.
	var kinds: Array[StringName] = _real_ids(2)
	GameState.add_ingredient(kinds[0], 4)
	GameState.add_obols(12)
	var before: Dictionary = _saved_state()
	var deck: Array[CardData] = GameState.deck.duplicate()
	assert_false(GameState.door_used_today)
	for resumed: bool in [false, true]:
		var dungeon: DungeonRun = await enter_dungeon_on(7)
		assert_true(GameState.door_used_today)
		harvest_all(dungeon)
		GameState.add_ingredient(kinds[1], 5)
		GameState.add_obols(99)
		GameState.set_flag(&"heard_in_this_run")
		await fight(dungeon, guard_for(dungeon.get_world(), 0))
		assert_ne(_saved_state(), before, "the run changed something")
		if resumed:
			var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveScenes.snapshot()))
			assert_eq(saved["id"], "dungeon")
			assert_eq(SaveScenes.validate_resume(&"dungeon", saved["data"]), "")
			SceneRouter.goto(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved["data"]})
			await wait_process_frames(3)
			dungeon = await wait_for_scene(&"dungeon") as DungeonRun
			assert_ne(_saved_state(), before)
		assert_true(dungeon.abandon())
		await wait_for_scene(&"bakery")
		assert_eq(_saved_state(), before, "everything is as before the run (resumed: %s)" % resumed)
		assert_eq(GameState.deck, deck)
		assert_false(GameState.door_used_today, "the door is open again")
		assert_true(GameState.get_flag(&"heard_in_this_run"), "what was heard stays heard")
