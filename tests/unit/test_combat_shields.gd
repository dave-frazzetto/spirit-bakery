extends GutTest
## Shield charges (SDD 6 FR-32, the Shielded archetype): each hit on a shielded enemy spends one charge and deals 0; a
## Sweep is one hit per enemy; charges persist across turns; Eclipse's halving ignores them. Numbers come from the
## fixtures (combat_test_kit.gd).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle_action() -> EnemyActionData:
	return K.action([K.blk(1, R.SELF)], R.OPPONENT_FRONT, "Idle")


func _events_on(e: CombatEngine, type: CombatEvent.Type, who: Combatant) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == type and ev.target == who:
			out.append(ev)
	return out


func test_a_hit_spends_one_charge_and_deals_nothing() -> void:
	var hit: Array[CardEffect] = [K.dmg(9)]
	var hand: Array[CardData] = [K.card(0, hit)]
	var e: CombatEngine = K.engine([K.shielded_enemy(30, 2, [K.action([K.dmg(1)])])], hand)
	var foe: Combatant = e.enemies[0]
	foe.block = 4
	assert_eq(foe.shield_charges, 2, "the enemy starts with its data's charges")
	e.play_card(0)
	assert_eq([foe.health, foe.block, foe.shield_charges], [30, 4, 1], "health and block untouched, one charge spent")
	var spent: Array[CombatEvent] = _events_on(e, CombatEvent.Type.SHIELD_CHANGED, foe)
	assert_eq(spent.size(), 1)
	assert_eq([spent[0].amount, spent[0].text], [1, "spent"])
	assert_eq(_events_on(e, CombatEvent.Type.DAMAGE, foe).size(), 0, "no DAMAGE event for a shielded hit")
	# Each turn starts a fresh sequence, so each play is exactly one hit: the second spends the last charge, the third
	# goes through normally.
	e.end_turn()
	e.hand = [K.card(0, hit)] as Array[CardData]
	e.play_card(0)
	assert_eq([foe.health, foe.shield_charges], [30, 0])
	e.end_turn()
	e.hand = [K.card(0, hit)] as Array[CardData]
	e.play_card(0)
	assert_eq(foe.health, 30 - 9, "without charges the hit deals its damage")
	assert_eq(_events_on(e, CombatEvent.Type.SHIELD_CHANGED, foe).size(), 2, "no charge left to spend")


func test_a_sweep_spends_one_charge_per_enemy_and_a_multi_hit_one_per_hit() -> void:
	var sweep: CardData = K.card(0, [K.dmg(5)], R.OPPONENT_ALL)
	var e: CombatEngine = K.engine([K.shielded_enemy(20, 1, [_idle_action()]), K.shielded_enemy(20, 2, [_idle_action()]),
			K.enemy(20, [_idle_action()])], [sweep])
	e.play_card(0)
	assert_eq([e.enemies[0].shield_charges, e.enemies[0].health], [0, 20])
	assert_eq([e.enemies[1].shield_charges, e.enemies[1].health], [1, 20])
	assert_eq(e.enemies[2].health, 15, "the unshielded enemy takes the hit")
	# Two hits (1 + one living enemy) spend two charges.
	var e2: CombatEngine = K.engine([K.shielded_enemy(20, 3, [_idle_action()])], [K.card(0, [K.multi_hit(4, CardEffect.Counter.LIVING_ENEMY)])])
	e2.play_card(0)
	assert_eq([e2.enemies[0].shield_charges, e2.enemies[0].health], [1, 20])


func test_charges_persist_across_turns() -> void:
	var e: CombatEngine = K.engine([K.shielded_enemy(20, 3, [K.action([K.dmg(1)])])])
	var foe: Combatant = e.enemies[0]
	foe.block = 5
	e.end_turn()
	e.end_turn()
	assert_eq(foe.block, 0, "block clears")
	assert_eq(foe.shield_charges, 3, "charges do not")


func test_halving_ignores_charges() -> void:
	var eclipse: CardData = K.card(0, [K.moon(4), K.halve(3)])
	var e: CombatEngine = K.engine([K.shielded_enemy(20, 2, [_idle_action()])], [eclipse])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 10, "halved through the shield")
	assert_eq(e.enemies[0].shield_charges, 2, "no charge spent")


func test_gain_shield_effect_gives_charges_to_an_ally() -> void:
	var giver: EnemyData = K.enemy(20, [K.action([K.shield_fx(2, R.ALLY_FRONT)], R.OPPONENT_FRONT, "Ward")], "Giver")
	var e: CombatEngine = K.engine([giver, K.enemy(20, [_idle_action()], "Ward")])
	e.end_turn()
	assert_eq(e.enemies[0].shield_charges, 0, "not the giver")
	assert_eq(e.enemies[1].shield_charges, 2, "the ally in front of it gets the charges")
	var gained: Array[CombatEvent] = _events_on(e, CombatEvent.Type.SHIELD_CHANGED, e.enemies[1])
	assert_eq(gained.size(), 1)
	assert_eq([gained[0].amount, gained[0].text], [2, "gained"])
	assert_eq(K.shield_fx(1).describe(), "Gain 1 Shield")


func test_clone_and_preview_keep_charges_apart() -> void:
	var e: CombatEngine = K.with_mana(K.engine([K.shielded_enemy(20, 2, [_idle_action()])], [K.card(1, [K.dmg(3)])]), 1)
	var copy: CombatEngine = e.clone()
	assert_eq(copy.enemies[0].shield_charges, 2, "the clone copies the charges")
	copy.enemies[0].shield_charges = 0
	assert_eq(e.enemies[0].shield_charges, 2, "and they are independent")
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	var outcome: PlayOutcomePreview.EnemyOutcome = preview.outcome_for(e.enemies[0])
	assert_eq([outcome.shields_spent, outcome.shields_after, outcome.health_lost], [1, 1, 0])
	assert_eq(e.enemies[0].shield_charges, 2, "the preview leaves the real engine alone")


func test_planner_key_sees_shield_charges() -> void:
	var a: CombatEngine = K.engine([K.shielded_enemy(20, 2, [_idle_action()])])
	var b: CombatEngine = K.engine([K.shielded_enemy(20, 1, [_idle_action()])])
	var planner := CombatPlanner.new()
	assert_ne(planner._key(a), planner._key(b))
