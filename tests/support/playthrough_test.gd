class_name PlaythroughTest
extends RoutedTest
## Base for whole-game playthroughs through the real scenes and the router. Dialogue is skipped.
##
## The dungeon is one host scene ([DungeonRun], id [code]dungeon[/code]) whose rooms are walked through the
## [RoomWorld] test API: harvest spots, trigger an enemy (grace skipped), take a door slot, use the centrepiece,
## use the pentagram. The full-loop tests check the FLOW (gathering, substance, rewards, perks, bakery,
## night shift, locks), not combat balance, so [method fight] forces each fight's result with the combat
## overlay's finish(). That way tuning cards, decks, enemies or rooms never breaks them; balance is measured by
## the sims (tests/support/run_combat_sim.gd). Real fights are played by [method play_fight] (bots or random
## legal actions), used by test_no_soft_lock and the combat scene tests.

## Run seed used by the playthroughs so rewards and offers are deterministic (any value works; it no longer has to
## win fights). PLAYTHROUGH_SEED=<n> in the environment overrides it.
const WINNING_SEED := 1

const WAY_HOME_LINE := &"obi_way_home_seen"

var bot: CombatBot


func before_each() -> void:
	await super.before_each()
	bot = CombatBot.new(CombatBot.Policy.STRONG, 1)
	# Obi's line in the first room with the small pentagram counts as heard (test_way_home hears it): the room is hers at once.
	GameState.set_flag(WAY_HOME_LINE)


func after_each() -> void:
	for i: int in 30:
		if not DialogueManager.is_playing():
			break
		DialogueManager.skip()
		await wait_process_frames(2)
	await super.after_each()


## Plays the combat overlay [param scene] to its end with [member bot] (or random legal actions when
## [param random_policy]). Returns the result the engine reported.
func play_fight(scene: CombatScene, random_policy: bool = false) -> CombatResult:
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
				scene.play_hand_card(index, engine.enemies.find(CombatPlanner.target_of(engine, step)))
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
		var target: int = int(plan.get("target", -1))
		for card: CardData in plays:
			if not CombatBot.same_turn(engine, turn):
				return
			# The bot aims only its first play; the aim then persists.
			scene.play_hand_card(engine.hand.find(card), target)
			target = -1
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
				scene.play_hand_card(pick.hand_index, engine.enemies.find(pick.target))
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


#region Dungeon
## Walks through the Abyss door of the bakery and returns the dungeon host, switched to instant playback and with its run
## reseeded to [param run_seed] (the door starts an unseeded run, so rewards would otherwise be random).
func enter_dungeon(bakery: Node, run_seed: int = -1) -> DungeonRun:
	bakery.enter_dungeon()
	var dungeon: DungeonRun = await wait_for_scene(&"dungeon") as DungeonRun
	if dungeon == null:
		return null
	var env_seed: String = OS.get_environment("PLAYTHROUGH_SEED")
	if run_seed < 0:
		run_seed = int(env_seed) if not env_seed.is_empty() else WINNING_SEED
	dungeon.instant = true
	dungeon.get_run().rng.seed = run_seed
	return dungeon


## Routes straight to the dungeon (instant) with its map generated from [param map_seed] and reseeds the run like
## [method enter_dungeon]: for tests that walk a known map. Returns the host.
func enter_dungeon_on(map_seed: int, run_seed: int = -1) -> DungeonRun:
	var dungeon: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, DungeonRun.KEY_MAP_SEED: map_seed}) as DungeonRun
	if dungeon == null:
		return null
	var env_seed: String = OS.get_environment("PLAYTHROUGH_SEED")
	if run_seed < 0:
		run_seed = int(env_seed) if not env_seed.is_empty() else WINNING_SEED
	dungeon.get_run().rng.seed = run_seed
	return dungeon


## Go to sleep (DayCycle.sleep, as the moon button does) and wake up in the bakery on the next day. The wake-up
## summary popup is presentation, so it is marked as seen. Returns the bakery.
func sleep_until_tomorrow() -> Node:
	DayCycle.sleep()
	GameState.last_day_summary = null
	SceneRouter.goto(&"bakery")
	await get_tree().process_frame
	return await wait_for_scene(&"bakery")


## Routes straight to the dungeon host (instant) with [param run] (null: the host starts one from GameState).
func open_dungeon(run: RunState = null) -> DungeonRun:
	var payload: Dictionary = {DungeonRun.KEY_INSTANT: true}
	if run != null:
		payload[SceneRouter.KEY_RUN] = run
	return await route(&"dungeon", payload) as DungeonRun


## Waits (max ~3 s) until the host is in one of [param states]. False on time-out (and fails the test).
func wait_for_state(dungeon: DungeonRun, states: Array[DungeonRun.State], max_frames: int = 180) -> bool:
	for i: int in max_frames:
		if is_instance_valid(dungeon) and dungeon.is_inside_tree() and states.has(dungeon.get_state()):
			return true
		await get_tree().process_frame
	var current: String = DungeonRun.State.keys()[dungeon.get_state()] if is_instance_valid(dungeon) else "freed"
	fail_test("Timed out waiting for dungeon state %s (current: %s)" % [states, current])
	return false


## Ends the room's grace period at once (grace only counts down in physics time while exploring).
func skip_grace(dungeon: DungeonRun) -> void:
	dungeon.get_world().get_rules().tick(1000.0)


## The living guard of door [param slot], or null.
func guard_for(world: RoomWorld, slot: int) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == RoomRules.Role.GUARD and enemy.blocked_slots().has(slot):
			return enemy
	return null


## The first living enemy with [param role], or null.
func first_enemy(world: RoomWorld, role: RoomRules.Role) -> WorldEnemy:
	for enemy: WorldEnemy in world.get_enemies():
		if enemy.role == role:
			return enemy
	return null


## Touches [param enemy] (grace skipped), or summons the boss at the pentagram, and returns the combat overlay once it is up.
func start_fight(dungeon: DungeonRun, enemy: WorldEnemy) -> CombatScene:
	skip_grace(dungeon)
	if enemy.role == RoomRules.Role.BOSS and dungeon.get_world().is_boss_waiting():
		assert_true(dungeon.get_world().use_pentagram(), "the pentagram summons the boss")
	else:
		assert_true(dungeon.get_world().trigger_encounter(enemy), "fight with %s starts" % enemy.name)
	if not await wait_for_state(dungeon, [DungeonRun.State.COMBAT] as Array[DungeonRun.State]):
		return null
	var scene: CombatScene = dungeon.get_combat_overlay() as CombatScene
	assert_not_null(scene, "combat overlay is up")
	if scene != null:
		await scene.wait_until_idle()
	return scene


## Fights [param enemy] with a forced result (the flow is under test, not balance). Won: takes the first reward
## card when [param take_reward] (else skips) and waits until the witch explores again; returns the host.
## Lost: returns the bakery ([method wait_for_home]).
func fight(dungeon: DungeonRun, enemy: WorldEnemy, won: bool = true, take_reward: bool = true) -> Node:
	var scene: CombatScene = await start_fight(dungeon, enemy)
	if scene == null:
		return null
	scene.finish(won)
	if not won:
		return await wait_for_home()
	await settle_reward(dungeon, take_reward)
	return dungeon


## Waits for the bakery after a lost run. On the way she picks [param picks] on the bring-home screen when it shows
## (what is picked already stays picked), goes home and says yes.
func wait_for_home(picks: Array[StringName] = []) -> Node:
	var screen: BringHomeScreen = await wait_for_bring_home()
	if screen != null:
		for id: StringName in picks:
			if not screen.choice().is_picked(id):
				screen.toggle(id)
		press(screen, "GoHomeButton")
		screen.confirm_panel().confirm()
	return await wait_for_scene(&"bakery")


## The bring-home screen, ready to pick, or null when the run went straight to the bakery.
func wait_for_bring_home(max_frames: int = 180) -> BringHomeScreen:
	for i: int in max_frames:
		var screen := SceneRouter.current_scene_node as BringHomeScreen if is_instance_valid(SceneRouter.current_scene_node) else null
		if screen != null and screen.is_ready_to_pick():
			return screen
		if SceneRouter.current_scene_id == &"bakery":
			return null
		await get_tree().process_frame
	fail_test("Timed out waiting for the way home (current: '%s')" % SceneRouter.current_scene_id)
	return null


## After a won fight: answers every level-up card offer (if any) and waits until exploring again.
func settle_reward(dungeon: DungeonRun, take_reward: bool = true) -> void:
	var waiting: Array[DungeonRun.State] = [DungeonRun.State.REWARD, DungeonRun.State.EXPLORING]
	if not await wait_for_state(dungeon, waiting):
		return
	# One offer per Obi level gained in the fight, one after another.
	var guard: int = 0
	while dungeon.get_state() == DungeonRun.State.REWARD and guard < 20:
		guard += 1
		var picker: RewardPicker = dungeon.get_reward_picker()
		assert_true(picker.visible, "reward picker shown")
		if take_reward or not picker.is_skippable():
			picker.choose(0)
		else:
			picker.skip()
		if not await wait_for_state(dungeon, waiting):
			return
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])


## Presses every gathering spot of the room until it is depleted. Returns the total gathered.
func harvest_all(dungeon: DungeonRun) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	var world: RoomWorld = dungeon.get_world()
	for spot: GatheringSpot in world.get_gathering_spots():
		var guard: int = 0
		while not spot.is_depleted() and guard < 100:
			guard += 1
			add_bundle(total, world.harvest(spot))
	return total


static func add_bundle(total: Dictionary[StringName, int], bundle: Dictionary[StringName, int]) -> void:
	for id: StringName in bundle:
		total[id] = total.get(id, 0) + bundle[id]


## The door slot of the current room that leads to [param id] (-1 when none).
func slot_to(dungeon: DungeonRun, id: StringName) -> int:
	var next: Array[MapNodeData] = dungeon.get_next_nodes()
	for i: int in next.size():
		if next[i].id == id:
			return i
	return -1


## Goes through door [param slot]: fights its guard first (forced win) when one stands there, checking the door
## stays shut while it lives. Returns the substance the guard fight awarded (0 when unguarded).
func take_door(dungeon: DungeonRun, slot: int, take_reward: bool = true) -> int:
	var world: RoomWorld = dungeon.get_world()
	var target: MapNodeData = dungeon.get_next_nodes()[slot]
	var substance: int = 0
	var guard: WorldEnemy = guard_for(world, slot)
	if guard != null:
		assert_false(world.enter_door(slot), "door %d is shut while its guard lives" % slot)
		substance = dungeon.substance_for(guard)
		await fight(dungeon, guard, true, take_reward)
	assert_true(world.enter_door(slot), "door %d opens" % slot)
	assert_eq(dungeon.get_run().current_node_id, target.id, "door %d leads to %s" % [slot, target.id])
	if dungeon.get_state() == DungeonRun.State.DIALOGUE:
		# A new game hears about the small pentagram first.
		await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "exploring the new room")
	return substance


## Uses the room's centrepiece, runs [param act] on the perk overlay, leaves it.
func use_perk(dungeon: DungeonRun, act: Callable) -> PerkScene:
	assert_true(dungeon.get_world().use_centrepiece(), "centrepiece used")
	var perk: PerkScene = dungeon.get_perk_overlay()
	assert_not_null(perk, "perk overlay opened")
	if perk == null:
		return null
	assert_eq(dungeon.get_state(), DungeonRun.State.PERK)
	if act.is_valid():
		await act.call(perk)
	for i: int in 30:
		if not perk.is_busy():
			break
		await wait_process_frames(2)
	perk.leave()
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	return perk


## In the final room: using the pentagram summons the boss; beats him (forced), uses the
## pentagram again to go home and checks the summary. Returns the boss fight's substance. Leaves the host on the summary.
func clear_final_room(dungeon: DungeonRun, take_reward: bool = true) -> int:
	var world: RoomWorld = dungeon.get_world()
	var boss: WorldEnemy = first_enemy(world, RoomRules.Role.BOSS)
	assert_not_null(boss, "the final room has a boss")
	if boss == null:
		return 0
	assert_true(world.is_boss_waiting(), "he is not there before the pentagram is used")
	var substance: int = dungeon.substance_for(boss)
	await fight(dungeon, boss, true, take_reward)
	assert_true(world.use_pentagram(), "the pentagram leads home once the boss is beaten")
	assert_eq(dungeon.get_state(), DungeonRun.State.SUMMARY, "run summary shown")
	return substance


## Walks [param path] (a list of MapNodeData from the start node to the final node) from the start room: harvests
## every spot, uses every perk with [method act_for] (unless [param use_features] is false), fights the guard at the chosen door of every room, takes the door to the next node, clears the final room,
## then returns to the bakery. Returns what the run brought home: harvested ingredients plus the substance won
## (under the dungeon settings' substance id).
func walk_path(dungeon: DungeonRun, path: Array, use_features: bool = true) -> Dictionary[StringName, int]:
	var brought: Dictionary[StringName, int] = {}
	var substance: int = 0
	var substance_id: StringName = dungeon.settings.substance.id
	assert_eq(dungeon.get_run().current_node_id, (path[0] as MapNodeData).id, "the run starts at the path's start")
	for i: int in path.size():
		var node: MapNodeData = path[i] as MapNodeData
		add_bundle(brought, harvest_all(dungeon))
		if node.is_perk() and use_features:
			await use_perk(dungeon, act_for(node.kind))
		if node.is_final:
			substance += await clear_final_room(dungeon)
			break
		var slot: int = slot_to(dungeon, (path[i + 1] as MapNodeData).id)
		assert_gte(slot, 0, "%s has a door to %s" % [node.id, (path[i + 1] as MapNodeData).id])
		if slot < 0:
			return brought
		substance += await take_door(dungeon, slot)
	if substance > 0:
		brought[substance_id] = brought.get(substance_id, 0) + substance
	press(dungeon, "ReturnButton")
	assert_not_null(await wait_for_scene(&"bakery"), "the summary goes home")
	return brought


## Brews the first two deck cards the cauldron accepts together ([method CardMerger.can_pair]).
func brew(cauldron: Node) -> void:
	var deck: Array[CardData] = (cauldron.get("run") as RunState).deck
	for i: int in deck.size():
		for j: int in range(i + 1, deck.size()):
			if CardMerger.can_pair(deck[i], deck[j]):
				cauldron.call(&"pick_card", i)
				cauldron.call(&"pick_card", j)
				cauldron.call(&"confirm")
				return


func sacrifice_first_card(altar: Node) -> void:
	altar.call(&"select_card", 0)
	altar.call(&"confirm")


func rest(campfire: Node) -> void:
	await campfire.call(&"rest")
	for i: int in 10:
		if not DialogueManager.is_playing():
			break
		await wait_process_frames(2)


## Buys the first card the bones pay for, then removes a card if the bones still allow it.
func shop(shop_scene: Node) -> void:
	var stock: Array[CardData] = shop_scene.call(&"get_stock")
	var session: ShopSession = shop_scene.get(&"session")
	for i: int in stock.size():
		if session.can_buy(i):
			shop_scene.call(&"buy", i)
			break
	if session.can_remove():
		shop_scene.call(&"select_removal", 0)
		shop_scene.call(&"confirm_removal")


func act_for(kind: MapNodeData.Kind) -> Callable:
	match kind:
		MapNodeData.Kind.CAULDRON:
			return func(scene: Node) -> void: brew(scene)
		MapNodeData.Kind.ALTAR:
			return func(scene: Node) -> void: sacrifice_first_card(scene)
		MapNodeData.Kind.CAMPFIRE:
			return func(scene: Node) -> void: await rest(scene)
		MapNodeData.Kind.SHOP:
			return func(scene: Node) -> void: shop(scene)
	return Callable()
#endregion
