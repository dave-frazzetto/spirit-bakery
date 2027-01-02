extends PlaythroughTest
## Random legal actions through the whole loop (bakery -> door -> rooms of the explorable dungeon -> bakery) never
## leave the player stuck. Fights are REAL: bots and random legal actions play them in the combat overlay. In each
## room the run randomly gathers, fights optional enemies, uses the perk, peeks at the map or abandons, then beats
## the guard of a random door and walks through it; the final room ends on the pentagram. Every seed must come
## back to the bakery with the persistent deck untouched.

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
const MAX_ROOMS := 30
## Longer sweeps (docs/balance/sweep.md): SOFT_LOCK_SEEDS=<first>-<last> plays those seeds instead of [constant SEEDS];
## SOFT_LOCK_MAX_HP=<n> gives the witch that much max health so the bots reach the deep rooms and the boss.
const ENV_SEEDS := "SOFT_LOCK_SEEDS"
const ENV_MAX_HP := "SOFT_LOCK_MAX_HP"

var _rng := RandomNumberGenerator.new()
## How far the last run went, printed per seed: rooms entered, the last node, fights played, enemies spawned mid-fight,
## the boss fight's outcome, how the run ended.
var _trace: Dictionary = {}


## Waits (max ~3 s) until the router shows one of [param ids] and the scene is ready.
func _wait_for_any(ids: Array[StringName]) -> Node:
	for i: int in 180:
		if ids.has(SceneRouter.current_scene_id) and not SceneRouter.is_changing() and is_instance_valid(SceneRouter.current_scene_node) and SceneRouter.current_scene_node.is_node_ready():
			return SceneRouter.current_scene_node
		await get_tree().process_frame
	fail_test("Soft lock: waited for %s but the router stayed on '%s'" % [ids, SceneRouter.current_scene_id])
	return null


func _random_perk(perk: Node, kind: MapNodeData.Kind) -> void:
	var size: int = (perk.get("run") as RunState).deck.size()
	match kind:
		MapNodeData.Kind.CAULDRON:
			for i: int in _rng.randi_range(0, 3):
				perk.call(&"pick_card", _rng.randi_range(0, size - 1))
			if _rng.randf() < 0.7:
				perk.call(&"confirm")
		MapNodeData.Kind.ALTAR:
			perk.call(&"select_card", _rng.randi_range(0, size - 1))
			if _rng.randf() < 0.5:
				perk.call(&"confirm")
			else:
				perk.call(&"cancel")
		MapNodeData.Kind.CAMPFIRE:
			if _rng.randf() < 0.6:
				await rest(perk)
		MapNodeData.Kind.SHOP:
			var session: ShopSession = perk.get(&"session")
			for i: int in _rng.randi_range(0, 3):
				perk.call(&"buy", _rng.randi_range(0, maxi(session.get_stock().size() - 1, 0)))
			if _rng.randf() < 0.5:
				perk.call(&"select_removal", _rng.randi_range(0, size - 1))
				if _rng.randf() < 0.7:
					perk.call(&"confirm_removal")
				else:
					perk.call(&"cancel_removal")


## Plays a real fight against [param enemy]. True when it was won and the witch explores again; false when the
## run went home (the bakery is current).
func _real_fight(dungeon: DungeonRun, enemy: WorldEnemy) -> bool:
	var scene: CombatScene = await start_fight(dungeon, enemy)
	if scene == null:
		return false
	_trace["fights"] = int(_trace.get("fights", 0)) + 1
	var engine: CombatEngine = scene.get_engine()
	var result: CombatResult = await play_fight(scene, _rng.randf() < 0.5)
	var spawned: int = _spawned(engine)
	if spawned > 0:
		_trace["spawned"] = int(_trace.get("spawned", 0)) + spawned
	if enemy.role == RoomRules.Role.BOSS:
		_trace["boss"] = "won" if result != null and result.won else "lost"
	if result == null or not result.won or result.health <= 0:
		_trace["end"] = "lost a fight (hp %d, turn %d)" % [result.health if result != null else -1, engine.turn]
		await wait_for_home()
		return false
	var waiting: Array[DungeonRun.State] = [DungeonRun.State.REWARD, DungeonRun.State.EXPLORING]
	if not await wait_for_state(dungeon, waiting):
		return false
	var guard: int = 0
	while dungeon.get_state() == DungeonRun.State.REWARD and guard < 20:
		guard += 1
		var picker: RewardPicker = dungeon.get_reward_picker()
		if _rng.randf() < 0.5 or not picker.is_skippable():
			picker.choose(_rng.randi_range(0, picker.get_offer().size() - 1))
		else:
			picker.skip()
		if not await wait_for_state(dungeon, waiting):
			return false
	return await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])


## Plays one run with random choices. Returns true when it ended in the bakery.
func _random_run(run_seed: int) -> bool:
	_rng.seed = run_seed
	bot = CombatBot.new(CombatBot.Policy.GREEDY, run_seed)
	var bakery: Node = await route(&"bakery")
	var dungeon: DungeonRun = await enter_dungeon(bakery, run_seed)
	if dungeon == null:
		return false
	for room: int in MAX_ROOMS:
		var world: RoomWorld = dungeon.get_world()
		var run: RunState = dungeon.get_run()
		var node: MapNodeData = run.get_current_node()
		_trace["rooms"] = room + 1
		_trace["node"] = String(node.id)
		if dungeon.get_state() == DungeonRun.State.DIALOGUE:
			# A new game hears about the small pentagram in the second room.
			await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
		assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "exploring room %s" % node.id)
		if _rng.randf() < 0.05:
			_trace["end"] = "abandoned"
			assert_true(dungeon.abandon())
			return await _wait_for_any([&"bakery"]) != null
		if _rng.randf() < 0.2:
			assert_true(dungeon.toggle_overview(), "the map opens while exploring")
			assert_true(dungeon.toggle_overview(), "and closes")
		for spot: GatheringSpot in world.get_gathering_spots():
			if _rng.randf() < 0.6:
				world.harvest(spot)
		if node.is_perk() and _rng.randf() < 0.7:
			await use_perk(dungeon, func(perk: Node) -> void: await _random_perk(perk, node.kind))
		for enemy: WorldEnemy in world.get_enemies():
			if enemy.role == RoomRules.Role.OPTIONAL and _rng.randf() < 0.3:
				if not await _real_fight(dungeon, enemy):
					return SceneRouter.current_scene_id == &"bakery"
		if node.is_final:
			var boss: WorldEnemy = first_enemy(world, RoomRules.Role.BOSS)
			if boss != null and not await _real_fight(dungeon, boss):
				return SceneRouter.current_scene_id == &"bakery"
			_trace["end"] = "pentagram"
			assert_true(world.use_pentagram(), "the pentagram opens once the boss is beaten")
			assert_eq(dungeon.get_state(), DungeonRun.State.SUMMARY)
			press(dungeon, "ReturnButton")
			return await _wait_for_any([&"bakery"]) != null
		var next: Array[MapNodeData] = dungeon.get_next_nodes()
		if next.is_empty():
			fail_test("Soft lock: room %s has no way forward" % node.id)
			return false
		var slot: int = _rng.randi_range(0, next.size() - 1)
		var guard: WorldEnemy = guard_for(world, slot)
		if guard != null and not await _real_fight(dungeon, guard):
			return SceneRouter.current_scene_id == &"bakery"
		assert_true(world.enter_door(slot), "door %d of %s opens once its guard is beaten" % [slot, node.id])
		if run.current_node_id != next[slot].id:
			fail_test("Soft lock: door %d of %s did not lead on" % [slot, node.id])
			return false
	fail_test("Soft lock: run did not end within %d rooms" % MAX_ROOMS)
	return false


func _seeds() -> Array[int]:
	var spec: String = OS.get_environment(ENV_SEEDS)
	if spec.is_empty():
		return SEEDS
	var bounds: PackedStringArray = spec.split("-")
	var seeds: Array[int] = []
	for run_seed: int in range(int(bounds[0]), int(bounds[bounds.size() - 1]) + 1):
		seeds.append(run_seed)
	return seeds


func test_random_legal_actions_always_reach_the_bakery() -> void:
	var max_hp: int = int(OS.get_environment(ENV_MAX_HP))
	for run_seed: int in _seeds():
		GameState.start_new_game()
		if max_hp > 0:
			GameState.max_health = max_hp
		var deck_before: Array[CardData] = GameState.deck.duplicate()
		_trace = {}
		var reached: bool = await _random_run(run_seed)
		gut.p("seed %d: %s" % [run_seed, _trace])
		assert_true(reached, "seed %d ends in the bakery" % run_seed)
		assert_eq(SceneRouter.current_scene_id, &"bakery", "seed %d" % run_seed)
		assert_eq(GameState.deck, deck_before, "seed %d leaves the persistent deck alone" % run_seed)
		for id: StringName in GameState.ingredients:
			assert_gt(GameState.ingredients[id], 0, "no empty ingredient entries")


## Enemies spawned mid-fight so far, alive or fallen.
static func _spawned(engine: CombatEngine) -> int:
	var n: int = 0
	for c: Combatant in engine.enemies + engine.fallen:
		if c.spawned:
			n += 1
	return n
