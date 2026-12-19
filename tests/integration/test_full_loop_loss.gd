extends PlaythroughTest
## Stage 5: a lost run and a second run after returning home, through the real scenes.
## The run walks door 0 until a room has something to gather (the edge of the abyss has nothing), harvests it,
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
	assert_eq(GameState.ingredients, gathered, "what was gathered or won before the loss is kept")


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
	var map_data: DungeonMapData = DungeonTestSupport.load_map()
	var path: Array = map_data.enumerate_paths()[0]
	var before: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	var dungeon: DungeonRun = await enter_dungeon(bakery)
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
