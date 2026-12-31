extends GutTest
## Debug contract rules (ADR debug-menu-reaches-the-live-run-through-a-core-contract): a live run recomputes its
## familiar bonuses and max HP, health clamps, the engine's debug kill goes through the normal loss path, and the
## LiveSession registry hands out only what is registered. In-memory fixtures only.


func _mods(max_hp: int, block: int = 0, sacrifice: bool = false) -> FamiliarModifiers:
	var star := StarData.new()
	star.max_health_bonus = max_hp
	star.start_block = block
	star.unlocks_sacrifice = sacrifice
	var mods := FamiliarModifiers.new()
	mods.add_star(star)
	return mods


func _run(mods: FamiliarModifiers = null) -> RunState:
	return RunState.start(null, [] as Array[CardData], 40, 1, mods)


func after_each() -> void:
	LiveSession.clear()


func test_lighting_a_star_raises_max_and_current_hp_by_the_same_delta() -> void:
	var run: RunState = _run()
	run.set_health(30)
	run.apply_familiar_modifiers(_mods(10, 2, true))
	assert_eq(run.max_health, 50)
	assert_eq(run.health, 40, "current HP moves by the delta")
	assert_eq(run.witch_passives().start_block, 2)
	assert_true(run.witch_passives().sacrifice_unlocked)


func test_putting_a_star_out_lowers_max_and_clamps_current_hp() -> void:
	var run: RunState = _run(_mods(10))
	assert_eq(run.max_health, 50)
	assert_eq(run.health, 50)
	run.apply_familiar_modifiers(null)
	assert_eq(run.max_health, 40)
	assert_eq(run.health, 40)
	assert_false(run.witch_passives().sacrifice_unlocked)


func test_losing_a_star_never_kills_a_living_witch() -> void:
	var run: RunState = _run(_mods(30))
	run.set_health(5)
	run.apply_familiar_modifiers(null)
	assert_eq(run.health, 1, "a living witch stays at 1 at least")
	run.set_health(0)
	run.apply_familiar_modifiers(_mods(10))
	assert_eq(run.health, 0, "a downed witch is not revived by a star")


func test_base_max_hp_change_keeps_the_star_bonus_on_top() -> void:
	var run: RunState = _run(_mods(10))
	run.set_health(20)
	run.set_base_max_health(60)
	assert_eq(run.base_max_health, 60)
	assert_eq(run.max_health, 70)
	assert_eq(run.health, 40, "moved by the +20 delta")
	run.set_base_max_health(30)
	assert_eq(run.max_health, 40)
	assert_eq(run.health, 10, "moved by the -30 delta")


func test_set_health_clamps_to_zero_and_max() -> void:
	var run: RunState = _run()
	run.set_health(999)
	assert_eq(run.health, run.max_health)
	run.set_health(-5)
	assert_eq(run.health, 0)


func test_engine_debug_kill_is_a_normal_loss() -> void:
	var foe: EnemyData = CombatTestKit.enemy(10)
	var engine: CombatEngine = CombatTestKit.engine([foe])
	engine.set_witch_health(7)
	assert_eq(engine.witch.health, 7)
	assert_false(engine.is_over())
	engine.set_witch_health(500)
	assert_eq(engine.witch.health, engine.witch.max_health)
	engine.set_witch_health(0)
	assert_true(engine.is_over())
	assert_false(engine.make_result().won)
	assert_eq(engine.make_result().health, 0)
	engine.set_witch_health(10)
	assert_eq(engine.witch.health, 0, "no revival once the fight is over")


func test_engine_debug_win_is_a_normal_win_with_the_witch_s_health() -> void:
	var engine: CombatEngine = CombatTestKit.engine([CombatTestKit.enemy(10), CombatTestKit.enemy(20)])
	engine.set_witch_health(7)
	engine.take_events()
	engine.win_now()
	assert_true(engine.is_over())
	assert_true(engine.make_result().won)
	assert_eq(engine.make_result().health, 7)
	assert_true(engine.enemies.is_empty())
	var events: Array[CombatEvent] = engine.take_events()
	assert_eq(events.filter(func(e: CombatEvent) -> bool: return e.type == CombatEvent.Type.ENEMY_DIED).size(), 2)
	assert_eq(events.back().type, CombatEvent.Type.FIGHT_ENDED)
	engine.win_now()
	assert_true(engine.take_events().is_empty(), "no second end")


func test_live_session_registers_and_unregisters_only_its_own_control() -> void:
	var first := LiveRunControl.new()
	var second := LiveRunControl.new()
	LiveSession.register_run(first)
	LiveSession.register_run(second)
	LiveSession.unregister_run(first)
	assert_eq(LiveSession.run, second, "an older run cannot remove a newer one")
	LiveSession.unregister_run(second)
	assert_null(LiveSession.run)
	var fight := LiveFightControl.new()
	LiveSession.register_fight(fight)
	assert_null(LiveSession.active_fight(), "an inactive fight is not handed out")
