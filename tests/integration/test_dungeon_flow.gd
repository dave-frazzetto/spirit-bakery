extends PlaythroughTest
## The explorable dungeon (Explorable Abyss SDD 3-13) driven through the DungeonRun host and its RoomWorld: one
## broad test per flow rule. Fights are forced through the combat overlay's finish(); rooms, encounters and yields
## come from the shipped data, so every expectation is derived from what the room holds, never pinned.

var map_data: DungeonMapData
var starting_deck: Array[CardData]


func before_each() -> void:
	await super.before_each()
	starting_deck = DungeonTestSupport.make_deck(6)
	GameState.set_deck(starting_deck)
	# A private copy of the map with a test reward pool, so shared data is not mutated.
	map_data = DungeonTestSupport.load_map(DungeonTestSupport.seed_with([MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP] as Array[MapNodeData.Kind])).duplicate() as DungeonMapData
	map_data.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)


func _new_run() -> RunState:
	return RunState.start(map_data, GameState.deck, GameState.max_health, 5)


## A run on the test map that already stands on [param id] (entered along the first path that reaches it).
func _run_at(id: StringName) -> RunState:
	var run: RunState = _new_run()
	for path: Array in map_data.enumerate_paths():
		var ids: Array = path.map(func(n: MapNodeData) -> StringName: return n.id)
		var at: int = ids.find(id)
		if at < 0:
			continue
		for i: int in at + 1:
			assert_true(run.enter_node(ids[i]), "run enters %s" % ids[i])
		return run
	fail_test("no path reaches %s" % id)
	return run


## A run standing in the first stitched room (optional enemies, guards and gathering spots; every middle room has them);
## the first node, the edge of the abyss, is a one-off room and is skipped.
func _combat_run() -> RunState:
	for path: Array in map_data.enumerate_paths():
		for entry: Variant in path:
			var node: MapNodeData = entry as MapNodeData
			if not node.is_final and node.level > 1:
				return _run_at(node.id)
	fail_test("the map has no stitched room")
	return _new_run()


## The first non-final node of [param kind] on the test map.
func _node_of(kind: MapNodeData.Kind) -> MapNodeData:
	for path: Array in map_data.enumerate_paths():
		for entry: Variant in path:
			var node: MapNodeData = entry as MapNodeData
			if node.kind == kind and not node.is_final:
				return node
	return null


func _substance() -> StringName:
	return (load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings).substance.id


func _bones_per_enemy() -> int:
	return (load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings).bones_per_enemy


func _wait_exploring(dungeon: DungeonRun) -> bool:
	return await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])


func test_a_new_run_starts_in_the_start_room_exploring() -> void:
	watch_signals(EventBus)
	var dungeon: DungeonRun = await open_dungeon()
	var run: RunState = dungeon.get_run()
	assert_not_null(run)
	assert_signal_emit_count(EventBus, "run_started", 1)
	assert_eq(run.deck, GameState.deck, "run deck holds the same cards")
	assert_false(is_same(run.deck, GameState.deck), "but it is a copy of the array")
	assert_eq(run.health, GameState.max_health)
	assert_eq(run.current_node_id, (run.map.enumerate_paths()[0][0] as MapNodeData).id, "start node entered")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)
	assert_not_null(dungeon.get_world().get_layout(), "a room is loaded")
	assert_eq(dungeon.get_next_nodes(), run.map.get_next_nodes(run.current_node_id), "doors lead to the next nodes")


func test_grace_blocks_fights_at_room_entry_and_after_each_fight() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var world: RoomWorld = dungeon.get_world()
	var enemy: WorldEnemy = first_enemy(world, RoomRules.Role.OPTIONAL)
	assert_not_null(enemy, "a combat room has an optional enemy")
	assert_true(world.get_rules().is_in_grace(), "grace on room entry")
	assert_false(world.trigger_encounter(enemy), "no fight during grace")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)
	await fight(dungeon, enemy, true, false)
	assert_true(world.get_rules().is_in_grace(), "grace again after the fight")
	var next: WorldEnemy = first_enemy(world, RoomRules.Role.GUARD)
	assert_false(world.trigger_encounter(next), "no fight right after a fight")
	skip_grace(dungeon)
	assert_true(world.trigger_encounter(next), "a touch fights once grace is over")


func test_a_guard_must_die_before_its_door_opens() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var world: RoomWorld = dungeon.get_world()
	var next: Array[MapNodeData] = dungeon.get_next_nodes()
	assert_gt(next.size(), 0)
	for slot: int in next.size():
		assert_not_null(guard_for(world, slot), "door %d is guarded in a combat room" % slot)
		assert_false(world.enter_door(slot), "door %d shut while its guard lives" % slot)
	var slot: int = next.size() - 1
	await fight(dungeon, guard_for(world, slot), true, false)
	assert_null(guard_for(world, slot), "the guard is gone for good")
	if next.size() > 1:
		assert_false(world.enter_door(0), "another guard's door stays shut")
	await take_door(dungeon, slot)
	assert_true(dungeon.get_run().has_visited(next[slot].id))


func _settings() -> DungeonSettings:
	return load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings


## Answers every level-up offer of the fight just won (taking the first card when [param take]). Returns how many.
func _answer_offers(dungeon: DungeonRun, take: bool) -> int:
	var offers: int = 0
	var waiting: Array[DungeonRun.State] = [DungeonRun.State.REWARD, DungeonRun.State.EXPLORING]
	while await wait_for_state(dungeon, waiting) and dungeon.get_state() == DungeonRun.State.REWARD and offers < 20:
		offers += 1
		assert_eq(dungeon.get_reward_picker().get_offer().size(), 3, "a level-up offers three cards")
		if take or not dungeon.get_reward_picker().is_skippable():
			dungeon.get_reward_picker().choose(0)
		else:
			dungeon.get_reward_picker().skip()
	return offers


func test_every_win_awards_substance_and_bones_and_each_obi_level_offers_cards() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var world: RoomWorld = dungeon.get_world()
	var run: RunState = dungeon.get_run()
	var settings: DungeonSettings = _settings()
	var substance: StringName = _substance()
	var expected: int = 0
	var optional: WorldEnemy = first_enemy(world, RoomRules.Role.OPTIONAL)
	expected += dungeon.substance_for(optional)
	var scene: CombatScene = await start_fight(dungeon, optional)
	scene.finish(true)
	var levels: int = ObiLevel.level_for(run.bones_gained, settings)
	assert_eq(await _answer_offers(dungeon, false), levels, "one offer per Obi level gained")
	await _wait_exploring(dungeon)
	assert_eq(GameState.get_ingredient_count(substance), expected, "a skipped reward still keeps the substance")

	var deck_before: int = run.deck.size()
	var guard: WorldEnemy = guard_for(world, 0)
	expected += dungeon.substance_for(guard)
	scene = await start_fight(dungeon, guard)
	scene.finish(true)
	var gained: int = ObiLevel.level_for(run.bones_gained, settings) - levels
	assert_eq(await _answer_offers(dungeon, true), gained, "levels gained in this fight, and only those, offer")
	await _wait_exploring(dungeon)
	assert_eq(run.deck.size(), deck_before + gained, "every taken reward joins the run deck")
	assert_eq(GameState.get_ingredient_count(substance), expected, "every win awards its substance")
	assert_eq(run.substance_gained, expected, "the run records it for the summary")
	var bones: int = (optional.encounter.enemies.size() + guard.encounter.enemies.size()) * _bones_per_enemy()
	assert_eq(run.bones, bones, "every defeated enemy gives its bones")
	assert_eq(dungeon.get_hud().get_shown_bones(), bones, "every bone landed")
	assert_eq(dungeon.get_hud().get_level_text(), "Lv %d" % run.obi_level(settings), "the EXP bar shows Obi's level")
	dungeon.get_hud().press_inventory()
	assert_true(dungeon.is_inventory_open(), "the HUD's Inventory button opens the inventory")
	assert_eq(dungeon.get_inventory().bones_text(), "Bones: %d" % bones, "the inventory shows the run's bones")
	dungeon.toggle_inventory()
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")


func test_a_well_heals_for_bones_once_and_refuses_the_poor() -> void:
	# A stitched room has a well when its seed says so: look for a node and a run seed that give one.
	var node_id: StringName = &""
	var run_seed: int = -1
	for node: MapNodeData in map_data.nodes:
		if node.recipe == null or node.level < 2 or not node.can_have_well():
			continue
		for candidate: int in 40:
			var planned: RoomPlanner.Planned = RoomPlanner.plan(node, node.next.size(), candidate)
			if planned != null and planned.plan.well != Vector2i(-1, -1):
				node_id = node.id
				run_seed = candidate
				break
		if run_seed >= 0:
			break
	assert_ne(node_id, &"", "some node and run seed give a room with a well")
	var run: RunState = _run_at(node_id)
	run.rng.seed = run_seed
	var dungeon: DungeonRun = await open_dungeon(run)
	assert_not_null(dungeon.get_world().get_well(), "the node's well replaced its gathering spot")
	assert_true(dungeon.approach_well())
	assert_true(await wait_for_state(dungeon, [DungeonRun.State.WELL] as Array[DungeonRun.State]))
	await wait_until(func() -> bool: return dungeon.get_well_panel().visible, 5.0)
	assert_false(dungeon.get_well_panel().is_feed_enabled(), "no bones: Feed is greyed out")
	dungeon.get_well_panel().leave()
	assert_true(await _wait_exploring(dungeon))
	run.add_bones(100)
	run.set_health(1)
	assert_true(dungeon.approach_well())
	await wait_until(func() -> bool: return dungeon.get_well_panel().visible, 5.0)
	assert_true(dungeon.get_well_panel().is_feed_enabled())
	dungeon.get_well_panel().feed()
	assert_true(await _wait_exploring(dungeon))
	assert_gt(run.health, 1, "the well healed")
	assert_lt(run.bones, 100, "it took bones")
	assert_eq(run.bones_gained, 100, "Obi's EXP unchanged")
	assert_true(dungeon.get_world().get_well().is_spent(), "the well goes dark")
	assert_eq(dungeon.get_hud().get_shown_health(), run.health, "every drop landed")


func test_empty_reward_pool_goes_straight_back_to_exploring() -> void:
	map_data.reward_pool = RewardPool.new()
	MoonlightOnboarding.mark_done()  # The fixed first offer would show even with an empty pool.
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var scene: CombatScene = await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL))
	scene.finish(true)
	assert_true(await _wait_exploring(dungeon))
	assert_false(dungeon.get_reward_picker().visible, "nothing to offer")


func test_defeat_brings_home_what_she_can_carry_and_the_substance_and_plays_obis_line() -> void:
	watch_signals(EventBus)
	MoonlightOnboarding.mark_done()  # Otherwise the meter's reveal line plays before Obi's defeat line.
	GameState.set_flag(&"first_defeat_seen")  # Not the first defeat, which has its own lines.
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var run: RunState = dungeon.get_run()
	run.add_card(DungeonTestSupport.make_card("Run only"))
	var gathered: Dictionary[StringName, int] = harvest_all(dungeon)
	assert_false(gathered.is_empty(), "a combat room has something to gather")
	var won: WorldEnemy = first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL)
	var substance: int = dungeon.substance_for(won)
	await fight(dungeon, won, true, false)
	var bakery: Node = await fight(dungeon, guard_for(dungeon.get_world(), 0), false)
	assert_not_null(bakery, "a lost fight goes home")
	assert_signal_emit_count(EventBus, "run_ended", 1)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
	# Obi's defeat line is the first dialogue; the bakery may then play its first-visit nudge.
	assert_signal_emitted_with_parameters(EventBus, "dialogue_started", [&"obi_defeat"], 0)
	# Nothing was picked by hand: everything when there were few enough kinds, else nothing.
	var kept: Dictionary[StringName, int] = {}
	if gathered.size() <= GameState.carry_home_kinds:
		kept = gathered.duplicate()
	if substance > 0:
		kept[_substance()] = kept.get(_substance(), 0) + substance
	assert_eq(GameState.ingredients, kept, "what she carried and the won substance are kept")
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")
	assert_true(run.ended)
	assert_false(run.won)


func test_a_won_fight_at_zero_health_counts_as_a_loss() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var run: RunState = dungeon.get_run()
	var scene: CombatScene = await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL))
	# As if the engine reported a double knock-out: won, but the witch is at 0 health.
	scene.set(&"_result", DungeonTestSupport.make_result(true, 0))
	scene.return_to_caller()
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_true(run.ended)
	assert_false(run.won)


func test_the_overview_toggles_only_while_exploring() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	assert_true(dungeon.toggle_overview(), "opens while exploring")
	assert_true(dungeon.is_overview_open())
	assert_false(dungeon.get_world().is_exploring(), "the world is paused under the map")
	assert_true(dungeon.toggle_overview(), "closes again")
	assert_false(dungeon.is_overview_open())
	assert_true(dungeon.get_world().is_exploring())
	var scene: CombatScene = await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL))
	assert_false(dungeon.toggle_overview(), "refused during a fight")
	scene.finish(true)
	assert_eq(dungeon.get_state(), DungeonRun.State.REWARD)
	assert_false(dungeon.toggle_overview(), "refused while a reward is offered")
	assert_false(dungeon.is_overview_open())


func test_the_inventory_toggles_only_while_exploring() -> void:
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	assert_true(dungeon.toggle_inventory(), "opens while exploring")
	assert_true(dungeon.is_inventory_open())
	assert_true(dungeon.get_inventory().visible)
	assert_false(dungeon.get_world().is_exploring(), "the world is paused under the inventory")
	assert_false(dungeon.toggle_overview(), "no map over the inventory")
	assert_true(dungeon.toggle_inventory(), "closes again")
	assert_false(dungeon.get_inventory().visible)
	assert_true(dungeon.get_world().is_exploring())
	assert_true(dungeon.toggle_overview())
	assert_false(dungeon.toggle_inventory(), "refused over the map")
	assert_true(dungeon.toggle_overview())
	var scene: CombatScene = await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL))
	assert_false(dungeon.toggle_inventory(), "refused during a fight")
	scene.finish(true)
	assert_false(dungeon.toggle_inventory(), "refused while a reward is offered")
	assert_false(dungeon.is_inventory_open())


func test_a_perk_centrepiece_works_once_per_visit() -> void:
	var node: MapNodeData = _node_of(MapNodeData.Kind.ALTAR)
	assert_not_null(node, "the map has an altar")
	var dungeon: DungeonRun = await open_dungeon(_run_at(node.id))
	var run: RunState = dungeon.get_run()
	var size_before: int = run.deck.size()
	assert_not_null(dungeon.get_world().get_centrepiece(), "the perk room has a centrepiece")
	await use_perk(dungeon, act_for(node.kind))
	assert_eq(run.deck.size(), size_before - 1, "the altar removed a card from the run deck")
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")
	dungeon.get_world().use_centrepiece()
	assert_null(dungeon.get_perk_overlay(), "a spent centrepiece opens nothing")
	assert_null(dungeon.open_perk(), "once per visit")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING)


func test_the_shop_trades_bones_for_cards_and_never_runs_out() -> void:
	var node: MapNodeData = _node_of(MapNodeData.Kind.SHOP)
	assert_not_null(node, "the map has a shop")
	if node == null:
		return
	var dungeon: DungeonRun = await open_dungeon(_run_at(node.id))
	var run: RunState = dungeon.get_run()
	run.add_bones(1000)
	var deck_before: int = run.deck.size()
	var shop_scene: PerkScene = await use_perk(dungeon, act_for(node.kind))
	assert_true(shop_scene is ShopScene, "the shop centrepiece opens the shop")
	assert_eq(run.deck.size(), deck_before, "bought one card and removed one")
	assert_lt(run.bones, 1000, "both cost bones")
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")
	assert_true(dungeon.get_world().use_centrepiece(), "the spirit can be visited again")
	assert_not_null(dungeon.get_perk_overlay(), "the shop is never spent")
	# He answers every talk, so the overlay is busy until his line has ended.
	for i: int in 30:
		if not dungeon.get_perk_overlay().is_busy():
			break
		await wait_process_frames(2)
	dungeon.get_perk_overlay().leave()
	await _wait_exploring(dungeon)


func test_the_final_pentagram_ends_the_run_won_with_the_deck_reset() -> void:
	watch_signals(EventBus)
	var final_id: StringName = (map_data.enumerate_paths()[0].back() as MapNodeData).id
	var dungeon: DungeonRun = await open_dungeon(_run_at(final_id))
	var run: RunState = dungeon.get_run()
	run.add_card(DungeonTestSupport.make_card("Run only"))
	var substance: int = await clear_final_room(dungeon, true)
	assert_true(run.ended and run.won)
	assert_signal_emit_count(EventBus, "run_ended", 1)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [true])
	if substance > 0:
		assert_true(dungeon.get_summary_counts().values().has(run.substance_gained), "the summary lists the substance as an icon")
	press(dungeon, "ReturnButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_eq(GameState.deck, starting_deck, "persistent deck is exactly as before the run")
	assert_signal_emit_count(EventBus, "run_ended", 1, "ended once")


func test_abandoning_from_the_pause_menu_asks_first_and_works_mid_fight() -> void:
	watch_signals(EventBus)
	var dungeon: DungeonRun = await open_dungeon(_combat_run())
	var label: String = dungeon.abandon_text
	var enemy: WorldEnemy = dungeon.get_world().get_enemies()[0]
	await start_fight(dungeon, enemy)
	assert_eq(dungeon.get_state(), DungeonRun.State.COMBAT)
	GameMenu.open()
	assert_true(GameMenu.press_scene_action(label), "the pause menu offers Abandon run")
	assert_true(GameMenu.confirm_panel().visible, "it asks first")
	assert_eq(GameMenu.confirm_panel().note_text(), dungeon.abandon_note, "and says what is lost")
	GameMenu.confirm_panel().decline()
	assert_true(GameMenu.is_open() and not GameMenu.confirm_panel().visible, "back to the menu")
	assert_eq(SceneRouter.current_scene_id, &"dungeon")
	assert_true(GameMenu.press_scene_action(label))
	GameMenu.confirm_panel().confirm()
	assert_false(GameMenu.is_open())
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_signal_emit_count(EventBus, "run_ended", 1)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
