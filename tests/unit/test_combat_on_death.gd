extends GutTest
## On-death effects and splits (SDD 6 FR-32, the Dies with a bang archetype): resolved right after the enemy dies,
## whatever killed it; spawns take its place, never more than max_living_enemies alive; spawned enemies give no
## bones (they never join the encounter). Numbers come from the fixtures (combat_test_kit.gd).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle_action() -> EnemyActionData:
	return K.action([K.blk(1, R.SELF)], R.OPPONENT_FRONT, "Idle")


func _types_from(e: CombatEngine, from: int) -> Array[CombatEvent.Type]:
	var out: Array[CombatEvent.Type] = []
	for ev: CombatEvent in e.event_log.slice(from):
		out.append(ev.type)
	return out


func _bomb(blast: int) -> EnemyData:
	return K.with_on_death(K.enemy(5, [_idle_action()], "Bomb"), [K.dmg(blast, R.OPPONENT_FRONT)] as Array[CardEffect])


func _spawns(e: CombatEngine) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.ENEMY_SPAWNED:
			out.append(ev)
	return out


func test_on_death_damage_hits_the_witch_right_after_the_death() -> void:
	var e: CombatEngine = K.engine([_bomb(5), K.enemy(20, [_idle_action()])], [K.card(0, [K.dmg(9)])])
	var hp: int = e.witch.health
	var bomb: Combatant = e.enemies[0]
	var from: int = e.event_log.size()
	e.play_card(0)
	assert_eq(e.witch.health, hp - 5, "the blast hits the witch")
	var types: Array[CombatEvent.Type] = _types_from(e, from)
	var died_at: int = types.find(CombatEvent.Type.ENEMY_DIED)
	assert_gt(died_at, -1)
	var trigger_at: int = types.find(CombatEvent.Type.ON_DEATH_TRIGGERED)
	assert_gt(trigger_at, died_at, "ON_DEATH_TRIGGERED after ENEMY_DIED")
	assert_eq(e.event_log[from + trigger_at].target, bomb)
	var blast: CombatEvent = null
	for i: int in range(trigger_at + 1, types.size()):
		if types[i] == CombatEvent.Type.DAMAGE:
			blast = e.event_log[from + i]
			break
	assert_not_null(blast)
	assert_eq([blast.target, blast.source, blast.amount], [e.witch, bomb, 5])


func test_a_sweep_kill_and_a_health_loss_kill_trigger_it_too() -> void:
	var e: CombatEngine = K.engine([_bomb(3), _bomb(4), K.enemy(30, [_idle_action()])], [K.card(0, [K.dmg(9)], R.OPPONENT_ALL)])
	var hp: int = e.witch.health
	e.play_card(0)
	assert_eq(e.witch.health, hp - 7, "both bombs swept away, both blasts hit")
	assert_eq(K.count_events(e, CombatEvent.Type.ON_DEATH_TRIGGERED), 2)
	# The health-loss path (Eclipse's halving uses it) runs the same death handling.
	var e2: CombatEngine = K.engine([_bomb(6), K.enemy(30, [_idle_action()])])
	var hp2: int = e2.witch.health
	var ctx := EffectContext.new(e2, e2.witch, R.OPPONENT_FRONT)
	ctx.lose_health(e2.enemies[0], e2.enemies[0].health)
	assert_eq(e2.witch.health, hp2 - 6)
	assert_eq(K.count_events(e2, CombatEvent.Type.ON_DEATH_TRIGGERED), 1)


func test_a_split_takes_the_dead_enemys_place_up_to_the_cap() -> void:
	var spawn: EnemyData = K.enemy(4, [_idle_action()], "Spawn")
	var splitter: EnemyData = K.with_on_death(K.enemy(5, [_idle_action()], "Splitter"), [K.spawn_fx(spawn, 2)] as Array[CardEffect])
	var front: EnemyData = K.enemy(20, [_idle_action()], "Front")
	var back: EnemyData = K.enemy(20, [_idle_action()], "Back")
	var e: CombatEngine = K.engine([front, splitter, back], [K.card(0, [K.dmg(9)])])
	e.play_card(0, e.enemies[1])
	assert_eq(e.enemies.size(), 4)
	var names: Array[String] = []
	for c: Combatant in e.enemies:
		names.append(c.display_name)
	assert_eq(names, ["Front", "Spawn", "Spawn", "Back"], "both spawns stand where the splitter stood")
	assert_true(e.enemies[1].spawned and e.enemies[2].spawned)
	assert_false(e.enemies[0].spawned)
	var spawns: Array[CombatEvent] = _spawns(e)
	assert_eq(spawns.size(), 2)
	assert_eq([spawns[0].amount, spawns[1].amount], [1, 2], "amount = index in the enemies list")
	for ev: CombatEvent in spawns:
		var intent: bool = e.event_log.any(func(x: CombatEvent) -> bool: return x.type == CombatEvent.Type.INTENT_CHANGED and x.target == ev.target)
		assert_true(intent, "each spawn shows its intent")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 0)
	# With three others alive only one spawn fits under the cap of four.
	var e2: CombatEngine = K.engine([front, splitter, back, K.enemy(20, [_idle_action()], "Third")], [K.card(0, [K.dmg(9)])])
	e2.play_card(0, e2.enemies[1])
	assert_eq(e2.enemies.size(), e2.settings.max_living_enemies)
	assert_eq(_spawns(e2).size(), 1)
	assert_eq(K.count_events(e2, CombatEvent.Type.EFFECT_FAILED), 1, "the spawn that does not fit fails")


func test_the_last_enemy_splitting_keeps_the_fight_going() -> void:
	var spawn: EnemyData = K.enemy(4, [_idle_action()], "Spawn")
	var splitter: EnemyData = K.with_on_death(K.enemy(5, [_idle_action()], "Splitter"), [K.spawn_fx(spawn, 2)] as Array[CardEffect])
	var e: CombatEngine = K.engine([splitter], [K.card(0, [K.dmg(9)])])
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING)
	assert_eq(e.enemies.size(), 2)
	assert_eq(e.aim, e.enemies[0], "the aim moves to the first spawn")
	assert_eq(K.count_events(e, CombatEvent.Type.FIGHT_ENDED), 0)


func test_an_on_death_blast_that_kills_the_witch_loses_the_fight() -> void:
	var e: CombatEngine = K.engine([_bomb(99)], [K.card(0, [K.dmg(9)])], [], [], null, 10)
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)
	assert_eq(K.count_events(e, CombatEvent.Type.FIGHT_ENDED), 1)


func test_a_spawn_made_during_the_enemy_turn_acts_from_the_next_one() -> void:
	var hit: EnemyActionData = K.action([K.dmg(2)], R.OPPONENT_FRONT, "Nip")
	var spawn: EnemyData = K.enemy(4, [hit], "Spawn")
	var caller: EnemyData = K.enemy(30, [K.action([K.spawn_fx(spawn, 1)], R.OPPONENT_FRONT, "Call"), _idle_action()], "Caller")
	var e: CombatEngine = K.engine([caller])
	var hp: int = e.witch.health
	e.end_turn()
	assert_eq(e.enemies.size(), 2)
	assert_eq(e.enemies[1].display_name, "Spawn", "spawned right behind the caller")
	assert_eq(e.witch.health, hp, "the spawn did not act on the turn it appeared")
	e.end_turn()
	assert_eq(e.witch.health, hp - 2, "it acts on the next enemy turn")


func test_splits_never_touch_the_encounter() -> void:
	var spawn: EnemyData = K.enemy(4, [_idle_action()], "Spawn")
	var splitter: EnemyData = K.with_on_death(K.enemy(5, [_idle_action()], "Splitter"), [K.spawn_fx(spawn, 2)] as Array[CardEffect])
	var e: CombatEngine = K.engine([splitter], [K.card(0, [K.dmg(9)])])
	e.play_card(0)
	assert_eq(e.encounter.enemies.size(), 1, "no bones for spawns: the encounter still lists one enemy")
	assert_eq(e.encounter.enemies[0], splitter)


func test_clone_and_preview_with_splits() -> void:
	var spawn: EnemyData = K.enemy(4, [_idle_action()], "Spawn")
	var splitter: EnemyData = K.with_on_death(K.enemy(5, [_idle_action()], "Splitter"), [K.spawn_fx(spawn, 2)] as Array[CardEffect])
	var e: CombatEngine = K.with_mana(K.engine([splitter], [K.card(1, [K.dmg(9)]), K.card(1, [K.dmg(9)])]), 2)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.spawned, 2)
	assert_false(preview.fight_won, "a last enemy that splits does not win")
	assert_true(preview.outcome_for(e.enemies[0]).dies)
	assert_eq(e.enemies.size(), 1, "the preview leaves the real engine alone")
	assert_eq(e.enemies[0].health, 5)
	e.play_card(0)
	var copy: CombatEngine = e.clone()
	assert_eq(copy.enemies.size(), 2)
	assert_true(copy.enemies[0].spawned, "the clone keeps the spawned flag")
	assert_ne(copy.enemies[0], e.enemies[0])
	copy.enemies[0].health = 1
	assert_eq(e.enemies[0].health, 4, "the clone is independent")


func test_an_ally_rule_on_death_reaches_the_survivors_only() -> void:
	var rallier: EnemyData = K.with_on_death(K.enemy(5, [_idle_action()], "Rallier"), [K.attack_bonus_fx(2, R.ALLY_ALL)] as Array[CardEffect])
	var e: CombatEngine = K.engine([rallier, K.enemy(20, [_idle_action()], "A"), K.enemy(20, [_idle_action()], "B")], [K.card(0, [K.dmg(9)])])
	var dying: Combatant = e.enemies[0]
	e.play_card(0)
	assert_eq([e.enemies[0].attack_bonus, e.enemies[1].attack_bonus], [2, 2])
	assert_eq(dying.attack_bonus, 0, "the dead enemy gains nothing")
	assert_eq(e.witch.attack_bonus, 0)


func test_on_death_text_and_spawn_description() -> void:
	var spawn: EnemyData = K.enemy(4, [], "Mite")
	var data: EnemyData = K.with_on_death(K.enemy(5), [K.spawn_fx(spawn, 2)] as Array[CardEffect])
	assert_eq(data.on_death_text(), "Spawn 2 Mite")
	assert_eq(K.enemy(5).on_death_text(), "")
	assert_eq(K.spawn_fx(null, 1).describe(), "Spawn 1 ?")
