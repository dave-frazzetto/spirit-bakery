extends PlaythroughTest
## The music of the final room in the real run: it follows the witch's place in the boss's corridor, his fight plays the
## boss track, and after him there is silence, also when the run is saved and resumed.


func before_each() -> void:
	await super.before_each()
	# The real starter deck: a run holding cards made in memory cannot be saved.
	GameState.set_deck((load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards())


func _final_room() -> DungeonRun:
	var dungeon: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SceneRouter.KEY_SKIP_TO_LEVEL: 7,
			DungeonRun.KEY_MAP_SEED: 5}) as DungeonRun
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_true(dungeon.get_run().get_current_node().is_final)
	return dungeon


func _resume(dungeon: DungeonRun) -> DungeonRun:
	var saved: Dictionary = bytes_to_var(var_to_bytes(dungeon._save_provider()))
	return await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved}) as DungeonRun


func _music(dungeon: DungeonRun) -> DungeonMusic:
	return dungeon.get_node("%DungeonMusic") as DungeonMusic


func _track(dungeon: DungeonRun) -> AudioStreamPlayer:
	return _music(dungeon).get_node("Boss") as AudioStreamPlayer


## Stands her [param share] of the way down the corridor and lets every fade run out.
func _stand_at(dungeon: DungeonRun, share: float) -> void:
	var way: BossApproach = dungeon.get_world().get_boss_approach()
	var at: Vector2 = way.start.lerp(way.end, share)
	dungeon.get_world().teleport_witch(Vector3(at.x, 0.0, at.y))
	await _settle(dungeon)


func _settle(dungeon: DungeonRun) -> void:
	await wait_process_frames(2)
	_music(dungeon).get_levels().step(100.0)
	await wait_process_frames(2)


func test_from_the_corridor_to_the_silence_after_the_boss() -> void:
	var dungeon: DungeonRun = await _final_room()
	var levels: DungeonMusicLevels = _music(dungeon).get_levels()
	await _settle(dungeon)
	assert_almost_eq(levels.exploration_gain(), 1.0, 0.01, "full where the run starts, before the corridor")
	var silent_at: float = _music(dungeon).settings.silent_at
	await _stand_at(dungeon, silent_at * 0.5)
	assert_almost_eq(levels.exploration_gain(), 0.5, 0.02)
	await _stand_at(dungeon, silent_at)
	assert_almost_eq(levels.exploration_gain(), 0.0, 0.01)
	await _stand_at(dungeon, 0.0)
	assert_almost_eq(levels.exploration_gain(), 1.0, 0.01, "she walked back")

	dungeon = await _resume(dungeon)
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	await _settle(dungeon)
	assert_almost_eq(_music(dungeon).get_levels().exploration_gain(), 1.0, 0.01, "resumed with the boss alive")

	await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.BOSS))
	assert_true(_track(dungeon).playing, "the boss track")
	assert_eq(_track(dungeon).stream, _music(dungeon).settings.boss)

	dungeon = await _resume(dungeon)
	assert_true(_track(dungeon).playing, "resumed inside the boss fight")
	assert_true(first_enemy(dungeon.get_world(), RoomRules.Role.BOSS).visible, "with him there")
	assert_eq(dungeon.get_world().get_boss_gloom().get_darkness(), 1.0, "in his dark")
	assert_false(dungeon.get_world().get_pentagram().is_active())
	assert_eq(_music(dungeon).get_levels().boss_gain(), 1.0, "at once")
	assert_eq(_music(dungeon).get_levels().exploration_gain(), 0.0)
	await wait_for_state(dungeon, [DungeonRun.State.COMBAT] as Array[DungeonRun.State])
	(dungeon.get_combat_overlay() as CombatScene).finish(true)
	await settle_reward(dungeon)
	await _stand_at(dungeon, 0.0)
	_assert_silent(dungeon, "beaten, back at the corridor's start")

	dungeon = await _resume(dungeon)
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	await _settle(dungeon)
	_assert_silent(dungeon, "resumed with the boss beaten")
	# Debug: the same room built again brings the boss and the music back.
	assert_true(dungeon.rebuild_room(-1))
	await _settle(dungeon)
	assert_almost_eq(_music(dungeon).get_levels().exploration_gain(), 1.0, 0.01, "rebuilt")
	assert_false(_music(dungeon).stream_paused)


## Rule: saving before the summon or while it plays brings her back to the room's entrance with nobody summoned; the
## boss track waits until he is up.
func test_a_save_during_the_summon_forgets_it() -> void:
	var dungeon: DungeonRun = await _final_room()
	dungeon.instant = false
	skip_grace(dungeon)
	var world: RoomWorld = dungeon.get_world()
	world.teleport_witch(world.get_pentagram().global_position)
	assert_true(world.use_pentagram())
	assert_eq(dungeon.get_state(), DungeonRun.State.SUMMON)
	assert_false(world.is_exploring(), "she cannot walk")
	assert_false(dungeon.toggle_overview())
	assert_eq(dungeon.remove_room_enemies(), -1, "the debug menu waits")
	await wait_seconds(0.5)
	assert_false(_track(dungeon).playing, "silence until he is up")
	var again: DungeonRun = await _resume(dungeon)
	await wait_for_state(again, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_true(again.get_world().is_boss_waiting())
	assert_true(again.get_world().get_pentagram().is_active())
	assert_eq(again.get_world().get_boss_gloom().get_darkness(), 0.0)
	assert_gt(again.get_world().get_witch().global_position.distance_to(again.get_world().get_pentagram().global_position), 20.0)


## The whole scene at its real length: in the end the boss's fight is on, and leaving in the middle of it goes home.
func test_the_summon_plays_into_the_fight() -> void:
	var dungeon: DungeonRun = await _final_room()
	dungeon.instant = false
	skip_grace(dungeon)
	dungeon.get_world().use_pentagram()
	await wait_until(func() -> bool: return dungeon.get_state() == DungeonRun.State.COMBAT, 20.0)
	assert_eq(dungeon.get_state(), DungeonRun.State.COMBAT)
	assert_true(_track(dungeon).playing)
	assert_false(dungeon.get_world().get_pentagram().is_active())

	dungeon = await _final_room()
	dungeon.instant = false
	skip_grace(dungeon)
	dungeon.get_world().use_pentagram()
	await wait_seconds(1.4)
	assert_true(dungeon.abandon())
	assert_not_null(await wait_for_scene(&"bakery"))


## Rule: the debug menu's "Remove enemies" counts as beaten, also for a boss nobody summoned: no trap, no music.
func test_removing_a_waiting_boss_opens_the_way_home() -> void:
	var dungeon: DungeonRun = await _final_room()
	assert_gt(dungeon.remove_room_enemies(), 0)
	assert_true(dungeon.get_world().is_boss_beaten())
	assert_true(dungeon.get_world().use_pentagram())
	assert_eq(dungeon.get_state(), DungeonRun.State.SUMMARY)


func test_a_common_fight_in_the_final_room_keeps_the_combat_loop() -> void:
	var dungeon: DungeonRun = await _final_room()
	await _settle(dungeon)
	var enemy: WorldEnemy = first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL)
	if enemy == null:
		pending("no optional enemy with this seed")
		return
	var scene: CombatScene = await start_fight(dungeon, enemy)
	await _settle(dungeon)
	assert_almost_eq(_music(dungeon).get_levels().combat_gain(), 1.0, 0.01)
	assert_false(_track(dungeon).playing)
	scene.finish(true)
	await settle_reward(dungeon)
	await _stand_at(dungeon, 0.0)
	assert_almost_eq(_music(dungeon).get_levels().exploration_gain(), 1.0, 0.01)


func _assert_silent(dungeon: DungeonRun, text: String) -> void:
	var levels: DungeonMusicLevels = _music(dungeon).get_levels()
	assert_eq(levels.exploration_gain() + levels.combat_gain() + levels.boss_gain(), 0.0, text)
	assert_false(_track(dungeon).playing, text)
	assert_true(_music(dungeon).stream_paused, text)
