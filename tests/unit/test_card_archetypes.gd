extends GutTest
## Rules of the archetype cards (PRD card-archetypes): conditions on effects, Recoil, Charm on a lone enemy, Smitten, replaying the
## sequence, losing block and a maximum per hit. In-memory fixtures only.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const C = CardEffect.Condition
const N = CardEffect.Counter


func _attacker(damage: int, hp: int = 50, hits: int = 1) -> EnemyData:
	var effects: Array[CardEffect] = []
	for i: int in hits:
		effects.append(K.dmg(damage))
	return K.enemy(hp, [K.action(effects)] as Array[EnemyActionData], "Hitter")


## The meter's own gain is off here: Moonlight is only a probe set by the fixtures (the meter has its own tests).
func _engine(foes: Array[EnemyData], hand: Array[CardData], health: int = 40) -> CombatEngine:
	var s := CombatSettings.new()
	s.moonlight_per_resolution = 0
	s.moonlight_cap = 0
	return K.with_mana(K.engine(foes, hand, [], [], s, health), 99)


func _when(effect: CardEffect, when: CardEffect.Condition, value: int = 0, instead: int = 0) -> CardEffect:
	effect.when = when
	effect.value = value
	effect.instead = instead
	return effect


func _recoil(amount: int) -> RecoilEffect:
	var e := RecoilEffect.new()
	e.amount = amount
	return e


func _smitten(amount: int, multiplier: CardEffect.Counter = N.NONE) -> SmittenEffect:
	var e := SmittenEffect.new()
	e.amount = amount
	e.multiplier = multiplier
	return e


func _charm(others: bool = false) -> CharmEffect:
	var e := CharmEffect.new()
	e.others = others
	return e


func _sweep(card: CardData) -> CardData:
	card.sweep = true
	return card


#region Conditions
func test_instead_swaps_the_number_only_while_the_condition_holds() -> void:
	var guard: CardData = K.card(0, [_when(K.blk(1), C.BLOCK_AT_LEAST, 5, 4)], R.SELF)
	var e: CombatEngine = _engine([_attacker(1)], [guard, guard])
	e.play_card(0)
	assert_eq(e.witch.block, 1, "no block: the plain number")
	e = _engine([_attacker(1)], [guard])
	e.witch.block = 5
	assert_eq(guard.get_live_rules_text(e.live_info(guard)), "Gain 4 block", "the hand shows the better number")
	e.play_card(0)
	assert_eq(e.witch.block, 5 + 4, "5 block: the better number")
	assert_eq(guard.get_rules_text(), "Gain 1 block. With 5+ block, gain 4 instead")


func test_sequence_condition_counts_the_card_itself_and_every_replay() -> void:
	var quiet: CardData = K.card(0, [_when(K.blk(1), C.SEQUENCE_AT_LEAST, 2, 4)], R.SELF)
	var e: CombatEngine = _engine([_attacker(1)], [quiet, K.card(1, [])])
	e.play_card(0)
	assert_eq(e.witch.block, 1)
	e.play_card(0)
	assert_eq(e.witch.block, 1 + 4, "its replay sees two cards")


func test_half_health_and_charmed_conditions() -> void:
	var snack: CardData = K.card(0, [_when(K.blk(2), C.HALF_HEALTH, 0, 5)], R.SELF)
	var e: CombatEngine
	for health: int in [21, 20]:
		e = _engine([_attacker(1)], [snack], health)
		e.play_card(0)
		assert_eq(e.witch.block, 2 if health == 21 else 5, "health %d of 40" % health)
	# A draw that waits for its condition (Heart-Shaped Cookie).
	var cookie: CardData = K.card(0, [K.blk(2), _when(K.draw(1), C.ANY_CHARMED)], R.SELF)
	assert_eq(cookie.get_rules_text(), "Gain 2 block. If an enemy is charmed, draw 1 card")
	e = _engine([_attacker(1)], [cookie])
	e.draw_pile = [K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 0, "nobody charmed: no draw")
	e = _engine([_attacker(1)], [K.card(0, [_charm(), _when(K.draw(1), C.ANY_CHARMED)])])
	e.draw_pile = [K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 1, "charmed: draws")


func test_killed_condition_needs_a_kill_of_this_resolution() -> void:
	var star: CardData = K.card(0, [K.dmg(3), _when(K.draw(1), C.KILLED)])
	var e: CombatEngine = _engine([_attacker(1, 3), _attacker(1)], [star, star])
	e.draw_pile = [K.card(5, []), K.card(5, []), K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 2, "it defeated the first enemy: drew 1")
	e.play_card(0)
	assert_eq(e.hand.size(), 1, "nobody died the second time")


func test_intent_conditions_are_opposite_and_ignore_charm() -> void:
	var eyes: CardData = K.card(0, [_when(_charm(), C.INTENT_AT_MOST, 4), _when(K.blk(1), C.INTENT_ABOVE, 4)])
	for damage: int in [4, 5]:
		var e: CombatEngine = _engine([_attacker(damage), _attacker(1)], [eyes, K.card(1, [])])
		e.play_card(0)
		e.play_card(0)
		assert_eq(e.enemies[0].is_charmed(), damage == 4)
		assert_eq(e.witch.block, 0 if damage == 4 else 2, "attack %d: the replay decides the same way" % damage)
	assert_eq(eyes.get_rules_text(), "If the enemy's attack is 4 or less, Charm the enemy. Otherwise, gain 1 block")
#endregion


#region Recoil
func test_recoil_hurts_an_attacker_whose_hit_is_stopped() -> void:
	var e: CombatEngine = _engine([_attacker(5)], [K.card(0, [K.blk(3), _recoil(2)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 38, "the hit went partly through")
	assert_eq(e.enemies[0].health, 48)
	assert_null(e.witch.find_status_of(RecoilStatus), "gone at the start of her next turn")
	e.end_turn()
	assert_eq(e.enemies[0].health, 48)


func test_recoil_needs_a_stopped_hit_counts_shields_and_has_a_maximum() -> void:
	var e: CombatEngine = _engine([_attacker(5)], [K.card(0, [_recoil(2)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies[0].health, 50, "nothing stopped the hit")
	e = _engine([_attacker(5, 50, 2)], [K.card(0, [K.shield_fx(1), _recoil(9)], R.SELF)])
	e.play_card(0)
	assert_eq(e.witch.find_status_of(RecoilStatus).stacks, 6)
	e.end_turn()
	assert_eq(e.enemies[0].health, 44, "the shield stopped the first hit only")
	assert_eq(e.hits_stopped, 1)


func test_recoil_can_defeat_the_attacker_mid_action_and_win() -> void:
	var foe: EnemyData = K.enemy(2, [K.action([K.multi_hit(1, N.LIVING_ENEMY), K.poison_fx(3)])] as Array[EnemyActionData])
	var e: CombatEngine = _engine([foe, _attacker(1)], [K.card(0, [K.blk(1), _recoil(2)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies.size(), 1, "the first hit's Recoil defeated it")
	assert_eq(e.witch.health, 39, "only the other enemy's hit landed")
	assert_false(e.witch.statuses.any(func(s: StatusEffect) -> bool: return s is PoisonStatus))
	e = _engine([_attacker(1, 2)], [K.card(0, [K.blk(5), _recoil(2)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.WON)


func test_hits_stopped_count_the_last_enemy_turn() -> void:
	var angel: CardData = K.card(0, [K.blk(0)], R.SELF)
	(angel.effects[0] as BlockEffect).bonus_per = N.HITS_STOPPED
	(angel.effects[0] as BlockEffect).bonus_amount = 2
	var e: CombatEngine = _engine([_attacker(2, 50, 3)], [K.card(0, [K.blk(3)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	e.hand = [angel]
	e.mana = 9
	e.play_card(0)
	assert_eq(e.witch.block, 2 * 2, "two of three hits met block")
	e.hand.clear()
	e.end_turn()
	assert_eq(e.hits_stopped, 2, "recounted on every enemy turn: 4 block stop two hits of 2 again")
#endregion


#region Charm and Smitten
func test_a_lone_charmed_enemy_breaks_free_and_attacks_the_witch() -> void:
	var e: CombatEngine = _engine([_attacker(6)], [K.card(0, [K.spend(2), K.paid(_charm())])])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_true(e.enemies[0].is_charmed(), "it can be charmed")
	assert_eq(e.moonlight(), 0, "and that is paid")
	assert_eq(e.intent_damage(e.enemies[0]), 6, "the intent still threatens her")
	e.end_turn()
	assert_eq(e.witch.health, 34)
	assert_eq(e.enemies[0].health, 50)


func test_smitten_adds_to_a_charmed_enemys_hits_on_others_only() -> void:
	var e: CombatEngine = _engine([_attacker(3), _attacker(1)], [K.card(0, [_charm(), _smitten(2)])])
	e.play_card(0)
	assert_null(e.enemies[1].find_status_of(SmittenStatus), "only charmed enemies gain it")
	assert_eq(e.intent_hit_damage(e.enemies[0], e.enemies[0].next_action().effects[0] as DamageEffect), 5)
	e.end_turn()
	assert_eq(e.enemies[1].health, 45)
	assert_eq(e.witch.health, 39)
	assert_true(e.enemies[0].statuses.is_empty(), "both end with its turn")


func test_charm_others_spares_the_aimed_enemy() -> void:
	var e: CombatEngine = _engine([_attacker(1), _attacker(1), _attacker(1)], [K.card(0, [_charm(true)])])
	e.play_card(0, e.enemies[1])
	assert_eq(e.enemies.map(func(c: Combatant) -> bool: return c.is_charmed()), [true, false, true])


func test_a_charm_is_paid_once_and_its_replay_charms_for_free() -> void:
	var e: CombatEngine = _engine([_attacker(1), _attacker(1)], [K.card(0, [K.spend(2), K.paid(_charm())]), K.card(1, [])])
	e.gain_moonlight(5)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.moonlight(), 3, "the replay kept its Moonlight")


## FR-6: a spender pays whenever it can, even when its paid effect changes nothing now.
func test_smitten_is_paid_even_with_nobody_charmed() -> void:
	var spark: CardData = K.card(0, [K.spend(4), K.paid(_smitten(1, N.SEQUENCE_CARD))])
	var e: CombatEngine = _engine([_attacker(3), _attacker(1)], [spark])
	e.gain_moonlight(4)
	e.play_card(0)
	assert_eq(e.moonlight(), 0)
	# Charm and Smitten behind one gate: paid once, both fire on the replay too.
	e = _engine([_attacker(3), _attacker(1)], [_sweep(K.card(0, [K.spend(2), K.paid(_charm()), K.paid(_smitten(1))])), K.card(1, [])])
	e.gain_moonlight(4)
	e.play_card(0)
	e.play_card(0)
	assert_eq([e.moonlight(), e.enemies[1].find_status_of(SmittenStatus).stacks], [2, 2])


func test_smitten_scales_with_the_cards_in_the_sequence() -> void:
	var spark: CardData = _sweep(K.card(1, [K.dmg(1), K.spend(1), K.paid(_smitten(1, N.SEQUENCE_CARD))]))
	var e: CombatEngine = _engine([_attacker(3), _attacker(1)], [K.card(0, [_charm()]), spark])
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].find_status_of(SmittenStatus).stacks, 2, "played second: 2 cards in the sequence")
	assert_eq(spark.get_rules_text(), "Sweep. Deal 1 damage to every enemy. Spend 1: charmed enemies gain 1 Smitten per card in the sequence")
#endregion


#region Sequence, block and the maximum
func _moon_replay(cost: int) -> CardData:
	return K.card(cost, [K.spend(6), K.paid(ReplaySequenceEffect.new())], R.SELF)


func test_replaying_the_sequence_is_paid_once_and_never_loops() -> void:
	var e: CombatEngine = _engine([_attacker(1, 99)], [K.card(0, [K.dmg(1)]), _moon_replay(1), _moon_replay(2)])
	e.gain_moonlight(6)
	e.play_card(0)
	e.play_card(0)
	assert_eq(99 - e.enemies[0].health, 1 + 1 + 1)
	assert_eq(e.moonlight(), 0)
	e.gain_moonlight(100)
	var before: int = e.enemies[0].health
	e.play_card(0)
	assert_eq(before - e.enemies[0].health, 1 + 1 + 1, "the replay, then once per copy (the lit first copy replays for free)")
	assert_eq(e.moonlight(), 100 - 6, "only the new copy paid")


func test_replaying_an_empty_sequence_is_still_paid() -> void:
	var e: CombatEngine = _engine([_attacker(1)], [_moon_replay(0)])
	e.gain_moonlight(6)
	e.play_card(0)
	assert_eq(e.moonlight(), 0)


func test_block_thrown_at_every_enemy() -> void:
	var hit: DamageEffect = K.dmg(0)
	hit.bonus_per = N.BLOCK
	hit.bonus_amount = 1
	var card: CardData = _sweep(K.card(0, [K.spend(5), K.paid(hit), K.paid(LoseBlockEffect.new())]))
	var e: CombatEngine = _engine([_attacker(1), _attacker(1)], [card])
	e.witch.block = 8
	e.gain_moonlight(5)
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health, e.witch.block], [42, 42, 0])
	assert_eq(card.get_rules_text(), "Sweep. Spend 5: Deal your block as damage to every enemy, lose all your block")
	e.gain_moonlight(5)
	e.hand = [K.card(1, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.moonlight(), 5, "its lit replay pays nothing more")


## Rule: a merged card's text follows the order its sources resolve in (the first may change what the second reads).
func test_merged_text_keeps_the_order_of_its_sources() -> void:
	var first: CardData = K.card(0, [K.spend(5), K.paid(LoseBlockEffect.new())], R.SELF)
	var merged: CardData = CardMerger.merge(first, K.card(1, [K.blk(4)], R.SELF))
	assert_eq(merged.get_rules_text(), "Spend 5: lose all your block. Gain 4 block")
	assert_eq(merged.with_spore(K.card(0, [])).get_rules_text(), merged.get_rules_text())


func test_damage_stops_at_its_maximum_per_enemy() -> void:
	var fall: DamageEffect = K.mult_dmg(15, N.LIVING_ENEMY)
	fall.max_total = 20
	var e: CombatEngine = _engine([_attacker(1), _attacker(1)], [_sweep(K.card(0, [fall]))])
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health], [30, 30])
#endregion
