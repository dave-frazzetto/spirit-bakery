class_name PlaythroughTest
extends RoutedTest
## Base for whole-game playthroughs through the real scenes and the router. Dialogue is skipped.
##
## The full-loop tests check the FLOW (drops, rewards, perks, bakery, night shift, locks), not combat balance, so
## [method fight_node] forces the fight's result with the combat scene's finish(). That way tuning cards, decks or
## enemies never breaks them; balance is measured by the sims (tests/support/run_combat_sim.gd). Playing real fights
## is still covered by [method play_fight] (bots or random legal actions), used by test_no_soft_lock and the combat
## scene tests.

## Run seed used by the playthroughs so rewards and offers are deterministic (any value works; it no longer has to
## win fights). PLAYTHROUGH_SEED=<n> in the environment overrides it.
const WINNING_SEED := 1

var bot: CombatBot


func before_each() -> void:
	await super.before_each()
	bot = CombatBot.new(CombatBot.Policy.STRONG, 1)


func after_each() -> void:
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


## Waits for the combat scene, then plays the fight to its end with [member bot] (or random legal actions when
## [param random_policy]). Returns the result the engine reported.
func play_fight(random_policy: bool = false) -> CombatResult:
	var scene: CombatScene = await wait_for_scene(&"combat") as CombatScene
	if scene == null:
		return null
	scene.set_instant(true)
	await scene.wait_until_idle()
	var engine: CombatEngine = scene.get_engine()
	var turns: int = 0
	while not engine.is_over() and turns < 120:
		if random_policy and turns < 25:
			await _random_turn(scene, engine)
		else:
			await _bot_turn(scene, engine)
		turns += 1
	assert_true(engine.is_over(), "the fight ended (no stalled fight)")
	return engine.make_result()


## One bot turn through the scene API: the STRONG bot searches whole turns (replanning when a draw changed its
## hand), the GREEDY bot does its best batch of sacrifices and plays.
func _bot_turn(scene: CombatScene, engine: CombatEngine) -> void:
	if bot.policy == CombatBot.Policy.STRONG:
		await _strong_turn(scene, engine)
	else:
		await _greedy_turn(scene, engine)


func _strong_turn(scene: CombatScene, engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var replans: int = 0
	while CombatBot.same_turn(engine, turn) and replans < 12:
		replans += 1
		var plan: Array[Dictionary] = bot.planner.plan(engine, bot.rng)
		if plan.is_empty():
			break
		for step: Dictionary in plan:
			var index: int = engine.hand.find(step["card"] as CardData)
			if index < 0:
				break
			if int(step["type"]) == CombatAction.Type.PLAY:
				scene.play_hand_card(index)
			else:
				scene.sacrifice_hand_card(index)
			await scene.wait_until_idle()
			if not CombatBot.same_turn(engine, turn) or CombatPlanner.hand_signature(engine) != step["hand_after"]:
				break
		if not CombatBot.same_turn(engine, turn):
			return
		if CombatPlanner.hand_signature(engine) == plan[plan.size() - 1]["hand_after"]:
			break
	if CombatBot.same_turn(engine, turn):
		scene.end_turn()
		await scene.wait_until_idle()


func _greedy_turn(scene: CombatScene, engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var guard: int = 0
	while CombatBot.same_turn(engine, turn) and guard < 12:
		guard += 1
		var plan: Dictionary = bot.next_plan(engine)
		var sacs: Array[CardData] = plan["sacs"]
		var plays: Array[CardData] = plan["plays"]
		if sacs.is_empty() and plays.is_empty():
			break
		for card: CardData in sacs:
			if not CombatBot.same_turn(engine, turn):
				return
			scene.sacrifice_hand_card(engine.hand.find(card))
			await scene.wait_until_idle()
		for card: CardData in plays:
			if not CombatBot.same_turn(engine, turn):
				return
			scene.play_hand_card(engine.hand.find(card))
			await scene.wait_until_idle()
	if CombatBot.same_turn(engine, turn):
		scene.end_turn()
		await scene.wait_until_idle()


func _random_turn(scene: CombatScene, engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var guard: int = 0
	while CombatBot.same_turn(engine, turn) and guard < 60:
		guard += 1
		var actions: Array[CombatAction] = engine.legal_actions()
		var pick: CombatAction = actions[bot.rng.randi_range(0, actions.size() - 1)]
		match pick.type:
			CombatAction.Type.PLAY:
				scene.play_hand_card(pick.hand_index)
				await scene.wait_until_idle()
			CombatAction.Type.SACRIFICE:
				scene.sacrifice_hand_card(pick.hand_index)
				await scene.wait_until_idle()
			_:
				scene.end_turn()
				await scene.wait_until_idle()
				return
	if CombatBot.same_turn(engine, turn):
		scene.end_turn()
		await scene.wait_until_idle()


## Presses the Door in the bakery and returns the dungeon map with its run reseeded to [param run_seed]
## (the door starts an unseeded run, so fights and rewards would otherwise be random).
func enter_dungeon(bakery: Node, run_seed: int = -1) -> Node:
	press(bakery, "DoorButton")
	var map: Node = await wait_for_scene(&"dungeon_map")
	var env_seed: String = OS.get_environment("PLAYTHROUGH_SEED")
	if run_seed < 0:
		run_seed = int(env_seed) if not env_seed.is_empty() else WINNING_SEED
	(map.get("run") as RunState).rng.seed = run_seed
	return map


## Enters the combat node [param id] from the map, forces a win (the flow is under test, not balance), takes the
## first reward card when [param take_reward], and returns the map again (or the bakery after the final node).
func fight_node(map: Node, id: StringName, take_reward: bool = true) -> Node:
	assert_true(map.call(&"choose_node", id), "node %s can be entered" % id)
	var scene: CombatScene = await wait_for_scene(&"combat") as CombatScene
	assert_not_null(scene, "combat scene opened for %s" % id)
	if scene == null:
		return null
	scene.finish(true)
	var next: Node = await wait_for_scene(&"dungeon_map")
	var picker: RewardPicker = next.get_node("%RewardPicker") as RewardPicker
	assert_true(picker.visible, "reward offered after %s" % id)
	if take_reward:
		picker.choose(0)
	else:
		picker.skip()
	return next


## Enters a perk node and runs [param act] on the perk scene, then leaves.
func visit_perk(map: Node, id: StringName, scene_id: StringName, act: Callable) -> Node:
	assert_true(map.call(&"choose_node", id), "perk node %s can be entered" % id)
	var perk: Node = await wait_for_scene(scene_id)
	if act.is_valid():
		await act.call(perk)
	perk.call(&"leave")
	return await wait_for_scene(&"dungeon_map")


func brew(cauldron: Node) -> void:
	var picker: DeckPicker = cauldron.get_node("%DeckPicker") as DeckPicker
	picker.pick(0)
	picker.pick(1)
	press(cauldron, "ConfirmButton")


func sacrifice_first_card(altar: Node) -> void:
	(altar.get_node("%DeckPicker") as DeckPicker).pick(0)
	press(altar, "ConfirmButton")


func rest(campfire: Node) -> void:
	press(campfire, "RestButton")
	for i: int in 10:
		if not DialogueManager.is_playing():
			break
		await wait_process_frames(2)


func act_for(kind: MapNodeData.Kind) -> Callable:
	match kind:
		MapNodeData.Kind.CAULDRON:
			return func(scene: Node) -> void: brew(scene)
		MapNodeData.Kind.ALTAR:
			return func(scene: Node) -> void: sacrifice_first_card(scene)
		MapNodeData.Kind.CAMPFIRE:
			return func(scene: Node) -> void: await rest(scene)
	return Callable()
