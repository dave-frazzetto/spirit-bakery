extends PlaythroughTest
## Stage 5: a lost run and a second run after returning home, through the real scenes.
## The loss is real: the witch enters the first fight at 1 health and only ends turns until an enemy hits.
## (Letting a bot play would depend on balance: it could win before the enemies act.)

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


func _lose_first_fight(bakery: Node) -> Node:
	var map: Node = await enter_dungeon(bakery)
	(map.get("run") as RunState).health = 1
	assert_true(map.call(&"choose_node", &"n1_combat"))
	var scene: CombatScene = await wait_for_scene(&"combat") as CombatScene
	scene.set_instant(true)
	await scene.wait_until_idle()
	var engine: CombatEngine = scene.get_engine()
	for turn: int in 10:
		if engine.is_over():
			break
		scene.end_turn()
		await scene.wait_until_idle()
	assert_true(engine.is_over(), "the fight ended")
	assert_false(engine.make_result().won, "the fight is lost")
	return await wait_for_scene(&"bakery")


func test_lost_run_plays_obis_line_and_returns_to_the_bakery_with_the_deck_intact() -> void:
	watch_signals(EventBus)
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	GameState.shift_locked = true  # as after a night shift
	var bakery: Node = await route(&"bakery")
	bakery = await _lose_first_fight(bakery)
	assert_false(GameState.shift_locked, "a lost run also unlocks the next night shift")
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	assert_eq(played.filter(func(t: StringName) -> bool: return t == &"obi_defeat").size(), 1, "Obi's defeat line played once")
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
	assert_eq(GameState.deck, deck_before, "deck unchanged by a lost run")
	assert_true(GameState.ingredients.is_empty(), "a lost fight drops nothing")


func test_second_run_after_returning_keeps_flags_and_does_not_replay_the_nudge() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	var bakery: Node = await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	assert_eq(played.count(&"obi_bakery_nudge"), 1)
	bakery = await _lose_first_fight(bakery)
	await wait_process_frames(3)
	assert_true(GameState.get_flag(&"intro_seen"), "intro flag kept")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"), "nudge flag kept")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "nudge not replayed after the lost run")
	assert_eq(played.count(&"intro"), 1)
	# Second run: win it from the same bakery scene.
	var map_data: DungeonMapData = DungeonTestSupport.load_map()
	var path: Array = map_data.enumerate_paths()[0]
	var map: Node = await enter_dungeon(bakery)
	for entry: Variant in path:
		var node: MapNodeData = entry as MapNodeData
		if node.is_combat():
			map = await fight_node(map, node.id, true)
			assert_not_null(map, "second run wins %s" % node.id)
			if node.is_final:
				break
		else:
			map = await visit_perk(map, node.id, node.get_perk_scene_id(), act_for(node.kind))
	press(map, "ReturnButton")
	bakery = await wait_for_scene(&"bakery")
	await wait_process_frames(3)
	assert_gte(GameState.get_ingredient_count(&"flour"), 2, "second run brought ingredients home")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "still no nudge replay after the second run")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))
