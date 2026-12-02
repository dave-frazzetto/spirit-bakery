extends PlaythroughTest
## Stage 5: a lost run and a second run after returning home, through the real scenes.
## The start room is harvested, then its first door guard is forced lost through the combat overlay's
## finish(false), so the test does not depend on balance.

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


## Harvests the start room, loses to its first door guard; returns the bakery and what was gathered.
func _lose_first_fight(bakery: Node) -> Array:
	var dungeon: DungeonRun = await enter_dungeon(bakery)
	var gathered: Dictionary[StringName, int] = harvest_all(dungeon)
	var guard: WorldEnemy = guard_for(dungeon.get_world(), 0)
	assert_not_null(guard, "the start room's first door is guarded")
	var home: Node = await fight(dungeon, guard, false)
	return [home, gathered]


func test_lost_run_plays_obis_line_and_returns_to_the_bakery_with_the_deck_intact() -> void:
	watch_signals(EventBus)
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	GameState.shift_locked = true  # as after a night shift
	var bakery: Node = await route(&"bakery")
	var lost: Array = await _lose_first_fight(bakery)
	bakery = lost[0]
	assert_not_null(bakery, "the lost fight goes home")
	assert_false(GameState.shift_locked, "a lost run also unlocks the next night shift")
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	assert_eq(played.filter(func(t: StringName) -> bool: return t == &"obi_defeat").size(), 1, "Obi's defeat line played once")
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
	assert_eq(GameState.deck, deck_before, "deck unchanged by a lost run")
	var gathered: Dictionary[StringName, int] = lost[1]
	assert_false(gathered.is_empty(), "the start room had something to gather")
	assert_eq(GameState.ingredients, gathered, "what was gathered before the loss is kept")


func test_second_run_after_returning_keeps_flags_and_does_not_replay_the_nudge() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	var bakery: Node = await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	assert_eq(played.count(&"obi_bakery_nudge"), 1)
	bakery = (await _lose_first_fight(bakery))[0]
	await wait_process_frames(3)
	assert_true(GameState.get_flag(&"intro_seen"), "intro flag kept")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"), "nudge flag kept")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "nudge not replayed after the lost run")
	assert_eq(played.count(&"intro"), 1)
	# Second run: win it from the same bakery scene.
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
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))
