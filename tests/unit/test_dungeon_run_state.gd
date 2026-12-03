extends GutTest
## RunState: deck copy semantics, forward-only movement, health and perks.

var map: DungeonMapData
var deck: Array[CardData]


func before_each() -> void:
	map = DungeonTestSupport.load_map()
	deck = DungeonTestSupport.make_deck(6)


func _start() -> RunState:
	return RunState.start(map, deck, 40, 1)


func test_run_copies_the_deck_and_starts_at_full_health() -> void:
	var run: RunState = _start()
	assert_eq(run.deck.size(), 6)
	assert_eq(run.health, 40)
	assert_eq(run.max_health, 40)
	run.add_card(DungeonTestSupport.make_card("Extra"))
	assert_eq(deck.size(), 6, "source deck array untouched by a reward card")


func test_removal_and_merge_do_not_touch_the_source_deck() -> void:
	var before: Array[CardData] = deck.duplicate()
	var run: RunState = _start()
	assert_true(run.remove_card_at(0))
	var merged: CardData = CardMerger.merge(run.deck[0], run.deck[1])
	assert_true(run.replace_cards(0, 1, merged))
	assert_eq(deck, before, "source deck holds the same cards in the same order")
	assert_eq(deck[0].display_name, "Card 0", "source cards are not renamed")


func test_game_state_deck_is_untouched_by_a_whole_run() -> void:
	GameState.set_deck(deck)
	var snapshot: Array[CardData] = GameState.deck.duplicate()
	var run: RunState = RunState.start(map, GameState.deck, GameState.max_health)
	run.add_card(DungeonTestSupport.make_card("Reward"))
	run.remove_card_at(2)
	run.replace_cards(0, 1, CardMerger.merge(run.deck[0], run.deck[1]))
	run.finish(true)
	assert_eq(GameState.deck, snapshot, "persistent deck identical after the run ended")
	GameState.start_new_game()


func test_merge_creates_a_new_card_and_leaves_sources_unchanged() -> void:
	var effect_card: CardData = deck[1]
	var cost_card: CardData = deck[2]
	var cost_before: int = cost_card.cost
	var merged: CardData = CardMerger.merge(effect_card, cost_card)
	assert_ne(merged, effect_card)
	assert_ne(merged, cost_card)
	assert_eq(effect_card.display_name, "Card 1")
	assert_eq(cost_card.cost, cost_before)
	assert_eq((merged.effects[0] as DungeonTestEffect).amount, 2, "effect copied from the effect card")
	(merged.effects[0] as DungeonTestEffect).amount = 99
	assert_eq((effect_card.effects[0] as DungeonTestEffect).amount, 2, "effects are copies, not shared")


func test_start_nodes_then_forward_only_movement() -> void:
	var run: RunState = _start()
	var starts: Array[MapNodeData] = run.get_available_nodes()
	assert_eq(starts.size(), map.get_start_nodes().size(), "the run offers the map's start nodes")
	var start: MapNodeData = starts[0]
	var second: Array[MapNodeData] = map.get_next_nodes(start.id)
	assert_false(second.is_empty(), "the start leads somewhere")
	assert_false(run.enter_node(second[0].id), "cannot skip the start")
	assert_true(run.enter_node(start.id))
	var ids: Array[StringName] = []
	for node: MapNodeData in run.get_available_nodes():
		ids.append(node.id)
	var expected: Array[StringName] = []
	for node: MapNodeData in second:
		expected.append(node.id)
	assert_eq(ids, expected, "only the start's links are open")
	assert_false(run.enter_node(start.id), "no revisits")
	assert_true(run.enter_node(second[0].id))


func test_every_node_has_a_way_forward_or_is_final() -> void:
	for node: MapNodeData in map.nodes:
		var run: RunState = _start()
		run.current_node_id = node.id
		if node.is_final:
			assert_eq(run.get_available_nodes().size(), 0)
		else:
			assert_gt(run.get_available_nodes().size(), 0, "%s is not a dead end" % node.id)


func test_ended_run_offers_no_moves() -> void:
	var run: RunState = _start()
	var start: StringName = run.get_available_nodes()[0].id
	assert_true(run.finish(false))
	assert_false(run.finish(true), "ending twice is ignored")
	assert_false(run.won)
	assert_eq(run.get_available_nodes().size(), 0)
	assert_false(run.enter_node(start), "not even the start node")


func test_heal_is_one_third_rounded_down_and_clamped() -> void:
	assert_eq(RunState.heal_amount_for(40, 1.0 / 3.0), 13)
	assert_eq(RunState.heal_amount_for(39, 1.0 / 3.0), 13)
	assert_eq(RunState.heal_amount_for(30, 1.0 / 3.0), 10)
	var run: RunState = _start()
	run.health = 20
	assert_eq(run.heal(13), 13)
	assert_eq(run.health, 33)
	assert_eq(run.heal(13), 7, "only the missing health is restored")
	assert_eq(run.health, 40)
	assert_eq(run.heal(13), 0)


func test_combat_health_is_clamped() -> void:
	var run: RunState = _start()
	run.set_health_from_combat(55)
	assert_eq(run.health, 40)
	run.set_health_from_combat(-3)
	assert_eq(run.health, 0)


func test_last_card_cannot_be_removed() -> void:
	var run: RunState = RunState.start(map, DungeonTestSupport.make_deck(2), 40, 1)
	assert_true(run.remove_card_at(0))
	assert_false(run.can_remove_card())
	assert_false(run.remove_card_at(0))
	assert_eq(run.deck.size(), 1)


func test_replace_cards_validates_indices() -> void:
	var run: RunState = _start()
	var merged: CardData = DungeonTestSupport.make_card("Merged")
	assert_false(run.replace_cards(1, 1, merged))
	assert_false(run.replace_cards(0, 9, merged))
	assert_false(run.replace_cards(0, 1, null))
	assert_true(run.replace_cards(4, 1, merged), "indices in either order")
	assert_eq(run.deck.size(), 5)
	assert_eq(run.deck[4], merged)


func test_perk_use_is_remembered_per_node() -> void:
	var run: RunState = _start()
	assert_false(run.is_perk_used(&"n3a_altar"))
	run.mark_perk_used(&"n3a_altar")
	assert_true(run.is_perk_used(&"n3a_altar"))
	assert_false(run.is_perk_used(&"n3b_altar"))


func test_gains_by_ingredient_merges_drops_and_substance() -> void:
	var run: RunState = _start()
	assert_true(run.gains_by_ingredient(&"goo").is_empty(), "nothing gained yet")
	var first: Dictionary[StringName, int] = {&"flour": 2}
	var second: Dictionary[StringName, int] = {&"flour": 1, &"sugar": 3}
	run.record_drops(first)
	run.record_drops(second)
	run.record_substance(4)
	var gains: Dictionary[StringName, int] = run.gains_by_ingredient(&"goo")
	assert_eq(gains, {&"flour": 3, &"sugar": 3, &"goo": 4} as Dictionary[StringName, int])
	assert_false(run.gains_by_ingredient(&"").has(&"goo"), "no substance id, no substance")
	gains[&"flour"] = 99
	assert_eq(run.gained[&"flour"], 3, "the result is a copy")


func test_seeded_runs_are_reproducible() -> void:
	assert_eq(RunState.start(map, deck, 40, 7).rng.randi(), RunState.start(map, deck, 40, 7).rng.randi())
