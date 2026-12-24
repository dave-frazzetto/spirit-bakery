extends GutTest
## Identical enemies start their action loops one step apart (ADR identical-enemies-start-their-action-loops-one-step-apart).

const K = preload("res://tests/support/combat_test_kit.gd")


func _loop3(title: String = "Foe") -> EnemyData:
	var d: EnemyData = K.enemy(20, [K.action([K.dmg(1)], Targeting.Rule.OPPONENT_FRONT, "A"), K.action([K.dmg(2)], Targeting.Rule.OPPONENT_FRONT, "B"), K.action([K.dmg(3)], Targeting.Rule.OPPONENT_FRONT, "C")], title)
	return d


func _indices(e: CombatEngine) -> Array[int]:
	var out: Array[int] = []
	for foe: Combatant in e.enemies:
		out.append(foe.action_index)
	return out


func test_copies_start_one_step_apart_and_wrap() -> void:
	var d: EnemyData = _loop3()
	var e: CombatEngine = K.engine([d, d, d, d])
	assert_eq(_indices(e), [0, 1, 2, 0], "per copy, front to back, wrapping the loop length")


func test_lone_enemy_and_other_types_are_unaffected() -> void:
	var a: EnemyData = _loop3("A")
	var b: EnemyData = _loop3("B")
	assert_eq(_indices(K.engine([a])), [0])
	assert_eq(_indices(K.engine([a, b, a, b])), [0, 0, 1, 1], "each type counts on its own")


func test_short_loop_wraps() -> void:
	var d: EnemyData = K.enemy(20, [K.action([K.dmg(1)])])
	assert_eq(_indices(K.engine([d, d])), [0, 0])


func test_intent_follows_the_stagger() -> void:
	var d: EnemyData = _loop3()
	var e: CombatEngine = K.engine([d, d])
	assert_ne(e.enemies[0].next_action(), e.enemies[1].next_action())


func test_spawned_copy_offsets_by_living_copies() -> void:
	var d: EnemyData = _loop3()
	var e: CombatEngine = K.engine([d])
	e.spawn_enemies(d, 2, 1, e.enemies[0])
	assert_eq(_indices(e), [0, 1, 2], "a batch counts the copies just inserted")
	e.enemies[1].health = 0
	e.spawn_enemies(d, 1, 3, e.enemies[0])
	assert_eq(e.enemies[3].action_index, 2, "a dead copy frees no offset it never counted")


func test_phase_two_restarts_the_loop() -> void:
	var d: EnemyData = _loop3()
	var c: Combatant = Combatant.make_enemy(d)
	c.start_offset(2)
	c.enter_phase_two()
	assert_eq(c.action_index, 0)
