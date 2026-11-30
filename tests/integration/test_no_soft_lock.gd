extends PlaythroughTest
## Stage 5: random legal actions through the whole loop (bakery -> map -> fights and perks -> bakery) never
## leave the player stuck. Every seed must come back to the bakery with the persistent deck untouched.

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
const MAX_STEPS := 60

var _rng := RandomNumberGenerator.new()


## Waits (max ~3 s) until the router shows one of [param ids] and the scene is ready.
func _wait_for_any(ids: Array[StringName]) -> Node:
	for i: int in 180:
		if ids.has(SceneRouter.current_scene_id) and not SceneRouter.is_changing() and is_instance_valid(SceneRouter.current_scene_node) and SceneRouter.current_scene_node.is_node_ready():
			return SceneRouter.current_scene_node
		await get_tree().process_frame
	fail_test("Soft lock: waited for %s but the router stayed on '%s'" % [ids, SceneRouter.current_scene_id])
	return null


func _random_perk(perk: Node, kind: MapNodeData.Kind) -> void:
	match kind:
		MapNodeData.Kind.CAULDRON:
			var picker: DeckPicker = perk.get_node("%DeckPicker") as DeckPicker
			var size: int = (perk.get("run") as RunState).deck.size()
			for i: int in _rng.randi_range(0, 3):
				picker.pick(_rng.randi_range(0, size - 1))
			var confirm: Button = perk.get_node("%ConfirmButton") as Button
			if not confirm.disabled and _rng.randf() < 0.7:
				confirm.pressed.emit()
		MapNodeData.Kind.ALTAR:
			var run: RunState = perk.get("run") as RunState
			(perk.get_node("%DeckPicker") as DeckPicker).pick(_rng.randi_range(0, run.deck.size() - 1))
			if _rng.randf() < 0.5:
				perk.call(&"confirm")
			else:
				perk.call(&"cancel")
		MapNodeData.Kind.CAMPFIRE:
			if _rng.randf() < 0.6:
				await rest(perk)


## Plays one run with random choices. Returns true when it ended in the bakery.
func _random_run(run_seed: int) -> bool:
	_rng.seed = run_seed
	bot = CombatBot.new(CombatBot.Policy.GREEDY, run_seed)
	var bakery: Node = await route(&"bakery")
	var map: Node = await enter_dungeon(bakery, run_seed)
	for step: int in MAX_STEPS:
		if SceneRouter.current_scene_id == &"bakery":
			return true
		var run: RunState = map.get("run") as RunState
		var picker: RewardPicker = map.get_node("%RewardPicker") as RewardPicker
		if (map.get_node("%SummaryOverlay") as Control).visible:
			press(map, "ReturnButton")
			await _wait_for_any([&"bakery"])
			return true
		if picker.visible:
			if _rng.randf() < 0.5:
				picker.choose(_rng.randi_range(0, picker.get_offer().size() - 1))
			else:
				picker.skip()
			await wait_process_frames(1)
			continue
		if _rng.randf() < 0.05:
			press(map, "AbandonButton")
			press(map, "AbandonButton")
			await _wait_for_any([&"bakery"])
			return true
		var options: Array[MapNodeData] = run.get_available_nodes()
		if options.is_empty():
			fail_test("Soft lock: run not ended but no node available")
			return false
		var node: MapNodeData = options[_rng.randi_range(0, options.size() - 1)]
		assert_true(map.call(&"choose_node", node.id))
		if node.is_combat():
			var result: CombatResult = await play_fight(_rng.randf() < 0.5)
			if result == null:
				return false
			if not result.won or result.health <= 0:
				await _wait_for_any([&"bakery"])
				return true
			map = await _wait_for_any([&"dungeon_map"])
		else:
			var perk: Node = await _wait_for_any([StringName(node.get_perk_scene_id())])
			await _random_perk(perk, node.kind)
			perk.call(&"leave")
			map = await _wait_for_any([&"dungeon_map"])
	fail_test("Soft lock: run did not end within %d steps" % MAX_STEPS)
	return false


func test_random_legal_actions_always_reach_the_bakery() -> void:
	for run_seed: int in SEEDS:
		GameState.start_new_game()
		var deck_before: Array[CardData] = GameState.deck.duplicate()
		var reached: bool = await _random_run(run_seed)
		assert_true(reached, "seed %d ends in the bakery" % run_seed)
		assert_eq(SceneRouter.current_scene_id, &"bakery", "seed %d" % run_seed)
		assert_eq(GameState.deck, deck_before, "seed %d leaves the persistent deck alone" % run_seed)
		for id: StringName in GameState.ingredients:
			assert_gt(GameState.ingredients[id], 0, "no empty ingredient entries")
