extends RoutedTest
## Stage 3: the dungeon driven through the real scenes and the router. Combat is
## the Stage 1 placeholder (or whatever answers to `finish(won)`), driven directly.

var map_data: DungeonMapData
var starting_deck: Array[CardData]


func before_each() -> void:
	await super.before_each()
	starting_deck = DungeonTestSupport.make_deck(6)
	GameState.set_deck(starting_deck)
	# A private copy of the map with a test reward pool, so shared data is not mutated.
	map_data = DungeonTestSupport.load_map().duplicate() as DungeonMapData
	map_data.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)


func _open_map(with_run: bool = true) -> Node:
	var payload: Dictionary = {}
	if with_run:
		payload[SceneRouter.KEY_RUN] = RunState.start(map_data, GameState.deck, GameState.max_health, 5)
	return await route(&"dungeon_map", payload)


func _run_of(scene: Node) -> RunState:
	return scene.get("run") as RunState


## Enters a combat node and finishes the fight; returns the map scene again.
func _fight(map: Node, node_id: StringName, won: bool) -> Node:
	assert_true(map.call(&"choose_node", node_id), "node %s can be entered" % node_id)
	var combat: Node = await wait_for_scene(&"combat")
	combat.call(&"finish", won)
	return await wait_for_scene(&"dungeon_map" if won else &"bakery")


func _pick_reward(map: Node, index: int = 0) -> void:
	var picker: RewardPicker = map.get_node("%RewardPicker") as RewardPicker
	assert_true(picker.visible, "reward picker is shown")
	assert_eq(picker.get_offer().size(), 3, "three cards offered")
	picker.choose(index)


## Leaves a perk node: enters it, runs [param act] on the scene, leaves.
func _visit_perk(map: Node, node_id: StringName, scene_id: StringName, act: Callable) -> Node:
	assert_true(map.call(&"choose_node", node_id))
	var perk: Node = await wait_for_scene(scene_id)
	if act.is_valid():
		await act.call(perk)
	perk.call(&"leave")
	return await wait_for_scene(&"dungeon_map")


func _bundle_total(path: Array[StringName]) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for id: StringName in path:
		var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle(map_data.get_node_data(id).drops)
		for key: StringName in bundle:
			total[key] = total.get(key, 0) + bundle[key]
	return total


#region Map
func test_map_without_run_starts_a_run_from_game_state() -> void:
	watch_signals(EventBus)
	var map: Node = await _open_map(false)
	var run: RunState = _run_of(map)
	assert_not_null(run)
	assert_eq(run.deck, GameState.deck, "run deck holds the same cards")
	assert_false(is_same(run.deck, GameState.deck), "but it is a copy of the array")
	assert_eq(run.health, GameState.max_health)
	assert_signal_emit_count(EventBus, "run_started", 1)


func test_all_map_nodes_are_drawn_with_forward_only_clicks() -> void:
	var map: Node = await _open_map()
	var views: Dictionary = map.get("_views")
	assert_eq(views.size(), map_data.nodes.size(), "every node has an icon")
	var enabled: Array[StringName] = []
	for id: StringName in views:
		if not (views[id] as MapNodeView).disabled:
			enabled.append(id)
	assert_eq(enabled, [&"n1_combat"] as Array[StringName], "only the start node is clickable")
	assert_false(map.call(&"choose_node", &"n5_final"), "locked nodes ignore clicks")
	assert_eq(SceneRouter.current_scene_id, &"dungeon_map")


func test_clicking_the_node_icon_enters_it() -> void:
	var map: Node = await _open_map()
	var view: MapNodeView = (map.get("_views") as Dictionary)[&"n1_combat"] as MapNodeView
	view.pressed.emit()
	assert_not_null(await wait_for_scene(&"combat"))


func test_combat_request_carries_run_deck_and_health() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	run.health = 25
	map.call(&"choose_node", &"n1_combat")
	await wait_for_scene(&"combat")
	var request: CombatRequest = SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_REQUEST) as CombatRequest
	assert_eq(request.health, 25)
	assert_eq(request.max_health, 40)
	assert_eq(request.deck, run.deck)
	assert_eq(SceneRouter.current_payload.get(SceneRouter.KEY_RETURN_SCENE), &"dungeon_map")
	assert_eq(SceneRouter.current_payload.get(SceneRouter.KEY_RETURN_PAYLOAD).get(SceneRouter.KEY_RUN), run)


func test_visited_current_and_available_states() -> void:
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	_pick_reward(map)
	var views: Dictionary = map.get("_views")
	assert_eq((views[&"n1_combat"] as MapNodeView).state, MapNodeView.State.CURRENT)
	assert_eq((views[&"n2_combat"] as MapNodeView).state, MapNodeView.State.AVAILABLE)
	assert_eq((views[&"n2_cauldron"] as MapNodeView).state, MapNodeView.State.AVAILABLE)
	assert_eq((views[&"n3a_altar"] as MapNodeView).state, MapNodeView.State.LOCKED)
	assert_false(map.call(&"choose_node", &"n1_combat"), "no revisits")


func test_deck_viewer_shows_run_deck() -> void:
	var map: Node = await _open_map()
	press(map, "DeckButton")
	assert_true((map.get_node("%DeckOverlay") as Control).visible)
	assert_eq((map.get_node("%DeckPicker") as DeckPicker).get_card_count(), 6)
	press(map, "DeckCloseButton")
	assert_false((map.get_node("%DeckOverlay") as Control).visible)
#endregion


#region Combat results
func test_win_adds_drops_and_offers_a_reward_card() -> void:
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	assert_eq(GameState.get_ingredient_count(&"flour"), 2)
	assert_eq(GameState.get_ingredient_count(&"sugar"), 1)
	assert_eq(GameState.get_ingredient_count(&"butter"), 1)
	assert_eq(GameState.get_ingredient_count(&"frog_eyes"), 1)
	var run: RunState = _run_of(map)
	var offer: Array[CardData] = (map.get_node("%RewardPicker") as RewardPicker).get_offer()
	var taken: CardData = offer[1]
	_pick_reward(map, 1)
	assert_eq(run.deck.size(), 7, "reward joins the run deck")
	assert_eq(run.deck[6], taken)
	assert_eq(GameState.deck.size(), 6, "persistent deck untouched")
	assert_false((map.get_node("%RewardPicker") as Control).visible)
	assert_true(run.can_enter(&"n2_combat"), "map is playable again")


func test_skipping_the_reward_leaves_the_deck_alone() -> void:
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	(map.get_node("%RewardPicker") as RewardPicker).skip()
	assert_eq(_run_of(map).deck.size(), 6)
	assert_true(map.call(&"choose_node", &"n2_cauldron"))


func test_empty_reward_pool_does_not_soft_lock() -> void:
	map_data.reward_pool = RewardPool.new()
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	assert_false((map.get_node("%RewardPicker") as Control).visible, "nothing to offer")
	assert_true(map.call(&"choose_node", &"n2_combat"), "straight back to the map")


func test_missing_reward_pool_does_not_soft_lock() -> void:
	map_data.reward_pool = null
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	assert_true(map.call(&"choose_node", &"n2_combat"))


func test_combat_win_does_not_stack_drops_on_reentry() -> void:
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	_pick_reward(map)
	await _visit_perk(map, &"n2_cauldron", &"cauldron", Callable())
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "perk visit adds nothing")


func test_loss_returns_to_bakery_with_nothing_kept() -> void:
	watch_signals(EventBus)
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	run.add_card(DungeonTestSupport.make_card("Run only"))
	var bakery: Node = await _fight(map, &"n1_combat", false)
	assert_not_null(bakery)
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	assert_signal_emit_count(EventBus, "run_ended", 1)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
	# Obi's defeat line is the first dialogue; the bakery may then play its first-visit nudge.
	assert_signal_emitted_with_parameters(EventBus, "dialogue_started", [&"obi_defeat"], 0)
	assert_eq(GameState.deck, starting_deck, "persistent deck is untouched")
	assert_eq(GameState.get_ingredient_count(&"flour"), 0, "a lost fight drops nothing")
	assert_true(run.ended)
	assert_false(run.won)


func test_return_from_combat_without_a_result_counts_as_a_loss() -> void:
	var run: RunState = RunState.start(map_data, GameState.deck, GameState.max_health, 5)
	assert_true(run.enter_node(&"n1_combat"))
	var bakery: Node = await route(&"dungeon_map", {SceneRouter.KEY_RUN: run})
	await wait_for_scene(&"bakery")
	assert_true(run.ended)
	assert_false(run.won)
	assert_eq(GameState.get_ingredient_count(&"flour"), 0, "no free combat skip")


func test_won_combat_at_zero_health_counts_as_a_loss() -> void:
	var run: RunState = RunState.start(map_data, GameState.deck, GameState.max_health, 5)
	assert_true(run.enter_node(&"n1_combat"))
	var result := CombatResult.new()
	result.won = true
	result.health = 0
	await route(&"dungeon_map", {SceneRouter.KEY_RUN: run, SceneRouter.KEY_COMBAT_RESULT: result})
	await wait_for_scene(&"bakery")
	assert_true(run.ended)
	assert_false(run.won)


func test_deck_overlay_does_not_open_while_busy() -> void:
	var map: Node = await _open_map()
	map.call(&"choose_node", &"n1_combat")
	map.call(&"_toggle_deck_overlay", true)
	assert_false((map.get("_deck_overlay") as Control).visible)


func test_loss_in_a_later_combat_keeps_earlier_drops() -> void:
	var map: Node = await _open_map()
	map = await _fight(map, &"n1_combat", true)
	_pick_reward(map)
	var bakery: Node = await _fight(map, &"n2_combat", false)
	assert_not_null(bakery)
	assert_eq(GameState.get_ingredient_count(&"flour"), 2, "the first combat's drops are kept")
	assert_eq(GameState.deck, starting_deck)


func test_abandoning_needs_two_presses_and_ends_the_run() -> void:
	watch_signals(EventBus)
	var map: Node = await _open_map()
	press(map, "AbandonButton")
	assert_eq(SceneRouter.current_scene_id, &"dungeon_map", "first press only arms it")
	press(map, "AbandonButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])
#endregion


#region Perk scenes
func test_campfire_heals_a_third_once_and_returns_to_the_map() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	run.health = 10
	await _fight(map, &"n1_combat", true)
	map = await wait_for_scene(&"dungeon_map")
	_pick_reward(map)
	assert_eq(_run_of(map).health, 10, "placeholder combat returns the request health")
	# Walk lane A to the campfire: combat, then campfire.
	map = await _fight(map, &"n2_combat", true)
	_pick_reward(map)
	assert_true(map.call(&"choose_node", &"n3a_campfire"))
	var camp: Node = await wait_for_scene(&"campfire")
	assert_eq((camp.get("run") as RunState), run, "the same run arrives in the perk scene")
	await camp.call(&"rest")
	assert_eq(run.health, 23, "10 + a third of 40, rounded down")
	await camp.call(&"rest")
	assert_eq(run.health, 23, "second rest does nothing")
	assert_true((camp.get_node("%RestButton") as Button).disabled)
	camp.call(&"leave")
	map = await wait_for_scene(&"dungeon_map")
	assert_eq(_run_of(map), run)
	assert_eq(run.current_node_id, &"n3a_campfire")


func test_campfire_never_heals_above_max() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	run.current_node_id = &"n3a_campfire"
	run.health = 38
	var camp: Node = await route(&"campfire", {SceneRouter.KEY_RUN: run, SceneRouter.KEY_RETURN_SCENE: &"dungeon_map", SceneRouter.KEY_RETURN_PAYLOAD: {SceneRouter.KEY_RUN: run}})
	await camp.call(&"rest")
	assert_eq(run.health, 40)
	assert_eq(DialogueManager.is_playing(), false)


func test_cauldron_merges_two_cards_once() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	var consumed_a: CardData = run.deck[0]
	var consumed_b: CardData = run.deck[1]
	map = await _fight(map, &"n1_combat", true)
	_pick_reward(map)
	assert_true(map.call(&"choose_node", &"n2_cauldron"))
	var cauldron: Node = await wait_for_scene(&"cauldron")
	var confirm: Button = cauldron.get_node("%ConfirmButton") as Button
	assert_true(confirm.disabled, "confirm disabled until both slots are filled")
	var picker: DeckPicker = cauldron.get_node("%DeckPicker") as DeckPicker
	picker.pick(0)
	assert_true(confirm.disabled, "one slot is not enough")
	picker.pick(1)
	assert_false(confirm.disabled)
	var preview: CardView = cauldron.get_node("%PreviewCard") as CardView
	assert_not_null(preview.card, "live preview shows the result")
	press(cauldron, "SwapButton")
	assert_eq(preview.card.cost, consumed_a.cost, "swapping changes the cost source")
	press(cauldron, "ConfirmButton")
	assert_eq(run.deck.size(), 6 + 1 - 1, "reward joined, two consumed, one created")
	assert_false(run.deck.has(consumed_a))
	assert_false(run.deck.has(consumed_b))
	assert_true(confirm.disabled, "once per visit")
	picker.pick(0)
	assert_eq(run.deck.size(), 6, "no second merge")
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")
	cauldron.call(&"leave")
	map = await wait_for_scene(&"dungeon_map")
	assert_eq(_run_of(map).deck.size(), 6)


func test_cauldron_with_too_few_cards_only_allows_leaving() -> void:
	var run: RunState = RunState.start(map_data, DungeonTestSupport.make_deck(1), 40, 1)
	run.current_node_id = &"n2_cauldron"
	var cauldron: Node = await route(&"cauldron", {SceneRouter.KEY_RUN: run})
	(cauldron.get_node("%DeckPicker") as DeckPicker).pick(0)
	assert_true((cauldron.get_node("%ConfirmButton") as Button).disabled)
	assert_eq(run.deck.size(), 1)
	cauldron.call(&"leave")
	assert_not_null(await wait_for_scene(&"dungeon_map"), "leave works without a return scene set")


func test_altar_removes_a_card_after_confirmation_once() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	var doomed: CardData = run.deck[2]
	map = await _fight(map, &"n1_combat", true)
	_pick_reward(map)
	map = await _fight(map, &"n2_combat", true)
	_pick_reward(map)
	assert_true(map.call(&"choose_node", &"n3a_altar"))
	var altar: Node = await wait_for_scene(&"altar")
	var panel: Control = altar.get_node("%ConfirmPanel") as Control
	assert_false(panel.visible)
	(altar.get_node("%DeckPicker") as DeckPicker).pick(2)
	assert_true(panel.visible, "a confirm step asks first")
	assert_eq(run.deck.size(), 8, "nothing removed yet")
	press(altar, "CancelButton")
	assert_false(panel.visible)
	assert_eq(run.deck.size(), 8)
	(altar.get_node("%DeckPicker") as DeckPicker).pick(2)
	press(altar, "ConfirmButton")
	assert_eq(run.deck.size(), 7)
	assert_false(run.deck.has(doomed))
	assert_eq(GameState.deck, starting_deck, "persistent deck untouched")
	(altar.get_node("%DeckPicker") as DeckPicker).pick(0)
	assert_false(panel.visible, "once per visit")
	assert_false(altar.call(&"confirm"))
	assert_eq(run.deck.size(), 7)
	altar.call(&"leave")
	assert_not_null(await wait_for_scene(&"dungeon_map"))


func test_altar_refuses_to_remove_the_last_card() -> void:
	var run: RunState = RunState.start(map_data, DungeonTestSupport.make_deck(1), 40, 1)
	var altar: Node = await route(&"altar", {SceneRouter.KEY_RUN: run})
	(altar.get_node("%DeckPicker") as DeckPicker).pick(0)
	assert_false((altar.get_node("%ConfirmPanel") as Control).visible)
	assert_false(altar.call(&"confirm"))
	assert_eq(run.deck.size(), 1)
	altar.call(&"leave")
	assert_not_null(await wait_for_scene(&"dungeon_map"))


func test_perk_scenes_run_standalone_and_with_empty_deck() -> void:
	GameState.set_deck([] as Array[CardData])
	for id: StringName in [&"campfire", &"cauldron", &"altar"]:
		var scene: Node = await route(id)
		assert_not_null(scene, "%s starts without payload" % id)
		scene.call(&"leave")
		assert_not_null(await wait_for_scene(&"dungeon_map"), "%s leaves" % id)


func test_a_perk_used_once_stays_used_when_the_scene_is_reopened() -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	run.current_node_id = &"n3a_altar"
	var payload: Dictionary = {SceneRouter.KEY_RUN: run, SceneRouter.KEY_RETURN_SCENE: &"dungeon_map", SceneRouter.KEY_RETURN_PAYLOAD: {SceneRouter.KEY_RUN: run}}
	var altar: Node = await route(&"altar", payload)
	(altar.get_node("%DeckPicker") as DeckPicker).pick(0)
	assert_true(altar.call(&"confirm"))
	var again: Node = await route(&"altar", payload)
	(again.get_node("%DeckPicker") as DeckPicker).pick(0)
	assert_false(again.call(&"confirm"), "the run remembers the altar was used")
	assert_eq(run.deck.size(), 5)
#endregion


#region Whole runs
func _play_lane(lane_a: bool) -> void:
	var map: Node = await _open_map()
	var run: RunState = _run_of(map)
	var path: Array[StringName]
	if lane_a:
		path = [&"n1_combat", &"n2_combat", &"n3a_campfire", &"n4a_cauldron", &"n5_final"]
	else:
		path = [&"n1_combat", &"n2_cauldron", &"n3b_altar", &"n4b_combat", &"n5_final"]
	watch_signals(EventBus)
	for id: StringName in path:
		var node: MapNodeData = map_data.get_node_data(id)
		if node.is_combat():
			map = await _fight(map, id, true)
			if id == &"n5_final":
				break
			_pick_reward(map)
		else:
			map = await _visit_perk(map, id, node.get_perk_scene_id(), _perk_action(node.kind))
		assert_eq(_run_of(map), run, "same run object throughout")
	# Final combat: reward, summary, back to the bakery.
	assert_eq(SceneRouter.current_scene_id, &"dungeon_map")
	_pick_reward(map)
	var summary: Control = map.get_node("%SummaryOverlay") as Control
	assert_true(summary.visible, "run complete panel")
	assert_true(run.ended and run.won)
	press(map, "ReturnButton")
	assert_not_null(await wait_for_scene(&"bakery"))
	assert_signal_emit_count(EventBus, "run_ended", 1)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [true])
	var expected: Dictionary[StringName, int] = _bundle_total(path)
	for id: StringName in expected:
		assert_eq(GameState.get_ingredient_count(id), expected[id], "ingredient %s" % id)
	assert_eq(GameState.deck, starting_deck, "persistent deck is exactly as before the run")


func _perk_action(kind: MapNodeData.Kind) -> Callable:
	match kind:
		MapNodeData.Kind.CAMPFIRE:
			return func(scene: Node) -> void: await scene.call(&"rest")
		MapNodeData.Kind.CAULDRON:
			return func(scene: Node) -> void:
				var picker: DeckPicker = scene.get_node("%DeckPicker") as DeckPicker
				picker.pick(0)
				picker.pick(1)
				scene.call(&"confirm")
		MapNodeData.Kind.ALTAR:
			return func(scene: Node) -> void:
				(scene.get_node("%DeckPicker") as DeckPicker).pick(0)
				scene.call(&"confirm")
	return Callable()


func test_full_winning_run_through_lane_a() -> void:
	await _play_lane(true)


func test_full_winning_run_through_lane_b() -> void:
	await _play_lane(false)


func test_the_final_combat_gives_enough_for_a_plain_bun_alone() -> void:
	var run: RunState = RunState.start(map_data, GameState.deck, 40, 1)
	run.current_node_id = &"n4b_combat"
	var map: Node = await route(&"dungeon_map", {SceneRouter.KEY_RUN: run})
	await _fight(map, &"n5_final", true)
	assert_gte(GameState.get_ingredient_count(&"flour"), 2)
	assert_gte(GameState.get_ingredient_count(&"sugar"), 1)
	assert_eq(GameState.get_ingredient_count(&"spirit_essence"), 1)


func test_losing_the_final_combat_still_ends_in_the_bakery() -> void:
	var run: RunState = RunState.start(map_data, GameState.deck, 40, 1)
	run.current_node_id = &"n4b_combat"
	var map: Node = await route(&"dungeon_map", {SceneRouter.KEY_RUN: run})
	await _fight(map, &"n5_final", false)
	assert_eq(SceneRouter.current_scene_id, &"bakery")
	assert_eq(GameState.get_ingredient_count(&"spirit_essence"), 0)


func test_there_is_always_a_way_forward_on_the_real_map() -> void:
	# Walk every path with a fresh run; each step must offer a clickable node.
	for path: Array in map_data.enumerate_paths():
		var run: RunState = RunState.start(map_data, GameState.deck, 40, 1)
		for node: MapNodeData in path:
			assert_true(run.can_enter(node.id), "%s is clickable" % node.id)
			run.enter_node(node.id)
		assert_eq(run.get_available_nodes().size(), 0, "path ends at the final combat")
#endregion

