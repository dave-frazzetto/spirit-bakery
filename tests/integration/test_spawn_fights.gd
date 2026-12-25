extends PlaythroughTest
## Spawning fights through the real dungeon overlay never soft-lock (the final balance sweep, docs/balance/sweep.md):
## a Brood Sac pair (the sacs split into mites mid-turn, up to the living cap) and the Brood Queen (spores, a Brood
## spawn, phase two), each played by the bot and by random legal actions over several seeds in the first stitched
## room, staged in depth with the camera re-framing on every spawn and death. Each fight must end, and a won fight must
## hand the witch back to the room (rewards settled); a lost one goes home. Flow only: the witch gets a big health
## pool so the fights reach their spawns, and no balance number is checked.

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6]
const ENCOUNTERS: Array = [["brood_sac", "brood_sac", "hex_moth"], ["brood_queen"]]


func _encounter(ids: Array) -> EncounterData:
	var encounter := EncounterData.new()
	var foes: Array[EnemyData] = []
	for id: String in ids:
		foes.append(load("res://data/enemies/%s.tres" % id) as EnemyData)
	encounter.enemies = foes
	return encounter


func test_spawning_fights_end_and_hand_the_room_back() -> void:
	var spawned_total: int = 0
	for ids: Array in ENCOUNTERS:
		for run_seed: int in SEEDS:
			GameState.start_new_game()
			GameState.set_flag(MoonlightOnboarding.FLAG)
			GameState.max_health = 500
			bot = CombatBot.new(CombatBot.Policy.GREEDY, run_seed)
			var dungeon: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true,
					SceneRouter.KEY_SKIP_TO_GENERATED: true}) as DungeonRun
			assert_not_null(dungeon)
			if dungeon == null:
				return
			assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State], 600))
			dungeon.get_run().rng.seed = run_seed
			var world: RoomWorld = dungeon.get_world()
			var enemy: WorldEnemy = world.get_enemies()[0]
			enemy.encounter = _encounter(ids)
			var scene: CombatScene = await start_fight(dungeon, enemy)
			assert_not_null(scene, "%s seed %d: the fight opens" % [ids, run_seed])
			if scene == null:
				continue
			var engine: CombatEngine = scene.get_engine()
			var result: CombatResult = await play_fight(scene, run_seed % 2 == 0)
			assert_not_null(result, "%s seed %d: the fight ended" % [ids, run_seed])
			spawned_total += _spawned(engine)
			if result != null and result.won:
				assert_true(await wait_for_state(dungeon, [DungeonRun.State.REWARD, DungeonRun.State.EXPLORING] as Array[DungeonRun.State]))
				await settle_reward(dungeon)
				assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]),
						"%s seed %d: a won fight hands the room back" % [ids, run_seed])
			else:
				assert_not_null(await wait_for_scene(&"bakery"), "%s seed %d: a lost fight goes home" % [ids, run_seed])
			gut.p("%s seed %d: %s, turns %d, enemies spawned %d" % [ids, run_seed,
					"won" if result != null and result.won else "lost", engine.turn, _spawned(engine)])
	assert_gt(spawned_total, 0, "the fights did spawn enemies")


## Enemies spawned mid-fight so far, alive or fallen.
static func _spawned(engine: CombatEngine) -> int:
	var n: int = 0
	for c: Combatant in engine.enemies + engine.fallen:
		if c.spawned:
			n += 1
	return n
