extends GutTest
## Rules of the archetype cards (PRD card-archetypes): conditions on effects, Recoil, Tempt (both targets at half), Craving, replaying the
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


func _craving(amount: int, multiplier: CardEffect.Counter = N.NONE) -> CravingEffect:
	var e := CravingEffect.new()
	e.amount = amount
	e.multiplier = multiplier
	return e


func _tempt(others: bool = false) -> TemptEffect:
	var e := TemptEffect.new()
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


func test_half_health_and_tempted_conditions() -> void:
	var snack: CardData = K.card(0, [_when(K.blk(2), C.HALF_HEALTH, 0, 5)], R.SELF)
	var e: CombatEngine
	for health: int in [21, 20]:
		e = _engine([_attacker(1)], [snack], health)
		e.play_card(0)
		assert_eq(e.witch.block, 2 if health == 21 else 5, "health %d of 40" % health)
	# A draw that waits for its condition (Heart-Shaped Cookie).
	var cookie: CardData = K.card(0, [K.blk(2), _when(K.draw(1), C.ANY_TEMPTED)], R.SELF)
	assert_eq(cookie.get_rules_text(), "Gain 2 block. If an enemy is Tempted, draw 1 card")
	e = _engine([_attacker(1)], [cookie])
	e.draw_pile = [K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 0, "nobody tempted: no draw")
	e = _engine([_attacker(1)], [K.card(0, [_tempt(), _when(K.draw(1), C.ANY_TEMPTED)])])
	e.draw_pile = [K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 1, "tempted: draws")


func test_killed_condition_needs_a_kill_of_this_resolution() -> void:
	var star: CardData = K.card(0, [K.dmg(3), _when(K.draw(1), C.KILLED)])
	var e: CombatEngine = _engine([_attacker(1, 3), _attacker(1)], [star, star])
	e.draw_pile = [K.card(5, []), K.card(5, []), K.card(5, [])] as Array[CardData]
	e.play_card(0)
	assert_eq(e.hand.size(), 2, "it defeated the first enemy: drew 1")
	e.play_card(0)
	assert_eq(e.hand.size(), 1, "nobody died the second time")


func test_intent_conditions_are_opposite_and_ignore_tempt() -> void:
	var eyes: CardData = K.card(0, [_when(_tempt(), C.INTENT_AT_MOST, 4), _when(K.blk(1), C.INTENT_ABOVE, 4)])
	for damage: int in [4, 5]:
		var e: CombatEngine = _engine([_attacker(damage), _attacker(1)], [eyes, K.card(1, [])])
		e.play_card(0)
		e.play_card(0)
		assert_eq(e.enemies[0].is_tempted(), damage == 4)
		assert_eq(e.witch.block, 0 if damage == 4 else 2, "attack %d: the replay decides the same way" % damage)
	assert_eq(eyes.get_rules_text(), "If the enemy's attack is 4 or less, Tempt the enemy. Otherwise, gain 1 block")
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


## The count runs from the end of the witch's turn until she ends the next one: a dying enemy's hit in her turn joins it.
func test_hits_stopped_count_on_into_the_witch_s_turn() -> void:
	var puff: EnemyData = _attacker(2, 1)
	puff.on_death_effects = [K.dmg(1)] as Array[CardEffect]
	var e: CombatEngine = _engine([puff, _attacker(2)], [K.card(0, [K.blk(9)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.hits_stopped, 2, "one hit from each")
	e.hand = [K.card(0, [K.blk(5)], R.SELF), K.card(1, [K.dmg(1)])]
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.hits_stopped, 3, "the burst met block too")
	assert_eq(e.clone().hits_stopped, 3, "previews and bots see it")


## Payback Pillow's shape: damage that grows with the stopped hits; the preview knows it before the play.
func test_damage_per_hit_stopped() -> void:
	var payback: CardData = K.card(0, [K.dmg(3)])
	(payback.effects[0] as DamageEffect).bonus_per = N.HITS_STOPPED
	(payback.effects[0] as DamageEffect).bonus_amount = 4
	var e: CombatEngine = _engine([_attacker(2, 50, 3)], [K.card(0, [K.blk(3)], R.SELF)])
	e.play_card(0)
	e.end_turn()
	e.hand = [payback]
	assert_eq(e.preview_play_outcome(0).enemies[0].health_lost, 3 + 4 * 2)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 50 - 3 - 4 * 2)
	assert_string_contains(payback.get_rules_text(), "+4 damage per hit your block stopped last turn")


## Pillow Shove's shape: as much damage as block, up to a maximum.
func test_damage_per_block_has_a_maximum() -> void:
	var shove: CardData = K.card(0, [K.dmg(1)])
	(shove.effects[0] as DamageEffect).multiplier = N.BLOCK
	(shove.effects[0] as DamageEffect).max_total = 10
	for block: int in [0, 4, 30]:
		var e: CombatEngine = _engine([_attacker(1)], [shove])
		e.witch.block = block
		e.play_card(0)
		assert_eq(e.enemies[0].health, 50 - mini(block, 10), "%d block" % block)
	assert_string_contains(shove.get_rules_text(), "1 damage per block, max 10")


## Porcupine Dream's shape: block always, Recoil only when the Moonlight is there.
func test_recoil_behind_a_spend_gate() -> void:
	var dream: CardData = K.card(0, [K.spend(4), K.blk(10), K.paid(_recoil(6))], R.SELF)
	for paid: bool in [false, true]:
		var e: CombatEngine = _engine([_attacker(1)], [dream])
		if paid:
			e.gain_moonlight(4)
		e.play_card(0)
		assert_eq(e.witch.block, 10)
		assert_eq(e.witch.find_status_of(RecoilStatus) != null, paid, "paid: %s" % paid)
#endregion


#region Tempt and Craving
## An enemy that does nothing (it never hits the witch nor anyone else).
func _idle(hp: int = 50, title: String = "Idle") -> EnemyData:
	return K.enemy(hp, [K.action([K.blk(0)])] as Array[EnemyActionData], title)


func _healths(e: CombatEngine) -> Array[int]:
	var out: Array[int] = []
	for foe: Combatant in e.enemies:
		out.append(foe.health)
	return out


func _applied(e: CombatEngine, status_id: StringName) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.STATUS_APPLIED and ev.status != null and ev.status.id == status_id:
			out.append(ev)
	return out


## Rule (ADR tempt-hits-the-witch-and-a-second-target-at-half): a Tempted enemy's attack hits the witch AND another enemy,
## every hit lowered by 50% and rounded down once; its intent shows the halved damage on the witch.
func test_a_tempted_enemy_hits_the_witch_and_another_enemy_at_half() -> void:
	var e: CombatEngine = _engine([_attacker(5, 50, 2), _idle()], [K.card(0, [_tempt()])])
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 2 + 2, "5 + 5 halved: 2 + 2 on the witch")
	assert_eq(e.intended_attack(e.enemies[0]), 10, "its own attack (Puppy Eyes, Pond Reflection) stays whole")
	e.end_turn()
	assert_eq(e.witch.health, 40 - 4)
	assert_eq(_healths(e), [50, 50 - 4] as Array[int], "the other enemy takes 2 + 2 too")
	assert_false(e.enemies[0].is_tempted(), "it lasts one action")
	# A 1-damage hit halves to nothing; Frail and the halving round once, at the end.
	e = _engine([_attacker(1), _idle()], [K.card(0, [_tempt()])])
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 0)
	e.end_turn()
	assert_eq([e.witch.health, e.enemies[1].health], [40, 50])
	e = _engine([_attacker(9), _idle()], [K.card(0, [_tempt(), K.frail_fx(2)])])
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 3, "9 x 0.8 x 0.5 = 3.6: 3")
	e.end_turn()
	assert_eq([e.witch.health, e.enemies[1].health], [40 - 3, 50 - 3], "Frail lowers both halves")


func test_a_lone_tempted_enemy_hits_itself_and_can_die() -> void:
	var e: CombatEngine = _engine([_attacker(6)], [K.card(0, [K.spend(2), K.paid(_tempt())])])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_true(e.enemies[0].is_tempted(), "it can be tempted")
	assert_eq(e.moonlight(), 0, "and that is paid")
	assert_eq(e.intent_damage(e.enemies[0]), 3, "the witch still takes half")
	e.end_turn()
	assert_eq([e.witch.health, e.enemies[0].health], [37, 47])
	e = _engine([_attacker(6, 3)], [K.card(0, [_tempt()])])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 37, "the witch is hit first")
	assert_eq(e.outcome, CombatEngine.Outcome.WON, "its own hit killed it: the fight is won")


## A lone Tempted enemy that kills itself stops its action there, like a Recoil kill: what was left of it never lands.
func test_a_tempted_enemy_that_kills_itself_stops_its_action() -> void:
	var moth: EnemyData = K.enemy(3, [K.action([K.dmg(6), K.frail_fx(2, R.OPPONENT_FRONT)], R.OPPONENT_FRONT, "Dust")], "Moth")
	var e: CombatEngine = _engine([moth], [K.card(0, [_tempt()])])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 37, "the witch is hit first")
	assert_eq(e.outcome, CombatEngine.Outcome.WON)
	assert_true(_applied(e, &"frail").is_empty(), "the rest of its action is dropped")


## The halving and the debuff split are the Tempted status's own numbers (data/statuses/tempted.tres).
func test_the_tempt_factors_come_from_the_status() -> void:
	var tempt := TemptStatus.new()
	tempt.id = &"tempted"
	tempt.hit_factor = 0.25
	tempt.debuff_factor = 1.0
	var fx := ApplyStatusEffect.new()
	fx.status = tempt
	var moth: EnemyData = K.enemy(50, [K.action([K.dmg(8), K.poison_fx(3)], R.OPPONENT_FRONT, "Dust")], "Moth")
	var e: CombatEngine = _engine([moth, _idle()], [K.card(0, [fx])])
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 2, "8 x 0.25")
	assert_eq(e.intent_poison(e.enemies[0]), 3, "a factor of 1 keeps every stack")
	e.end_turn()
	assert_eq([e.witch.health, e.enemies[1].health], [38, 48])


func test_a_tempted_enemys_block_does_nothing_and_its_support_works() -> void:
	var husk: EnemyData = K.enemy(50, [K.action([K.dmg(4), K.blk(5, R.ALLY_ALL), K.heal(3, R.ALLY_MOST_DAMAGED)], R.OPPONENT_FRONT, "Bulwark")], "Husk")
	var e: CombatEngine = _engine([husk, _idle()], [K.card(0, [_tempt()])])
	e.enemies[1].health = 40
	e.play_card(0)
	var block: BlockEffect = e.enemies[0].next_action().effects[1] as BlockEffect
	assert_eq(e.intent_block(e.enemies[0], block), 0, "no block shown")
	e.end_turn()
	assert_eq(K.count_events(e, CombatEvent.Type.BLOCK_GAINED), 0, "no block for itself or its allies")
	assert_eq(e.enemies[1].health, 40 - 2 + 3, "hit at half, then healed as usual")


func test_a_tempted_enemys_debuffs_split_at_half_rounded_up() -> void:
	var moth: EnemyData = K.enemy(50, [K.action([K.poison_fx(3), K.frail_fx(1, R.OPPONENT_FRONT)], R.OPPONENT_FRONT, "Dust")], "Moth")
	var e: CombatEngine = _engine([moth, _idle()], [K.card(0, [_tempt()])])
	e.play_card(0)
	assert_eq(e.intent_poison(e.enemies[0]), 2, "3 halved, rounded up")
	e.end_turn()
	var poison: Array[CombatEvent] = _applied(e, &"poison")
	assert_eq(poison.map(func(ev: CombatEvent) -> Array: return [ev.target, ev.amount]), [[e.witch, 2], [e.enemies[1], 2]])
	var frails: Array[CombatEvent] = _applied(e, &"frail")
	assert_eq(frails.map(func(ev: CombatEvent) -> Combatant: return ev.target), [e.witch, e.enemies[1]], "Frail 1 lands as 1 on both")


func test_craving_adds_to_a_tempted_enemys_hits_on_enemies_only() -> void:
	var e: CombatEngine = _engine([_attacker(3), _idle()], [K.card(0, [_tempt(), _craving(2)])])
	e.play_card(0)
	assert_null(e.enemies[1].find_status_of(CravingStatus), "only tempted enemies gain it")
	assert_eq(e.intent_hit_damage(e.enemies[0], e.enemies[0].next_action().effects[0] as DamageEffect), 1, "never on the witch: 3 halved")
	e.end_turn()
	assert_eq(e.enemies[1].health, 50 - 2, "(3 + 2) halved on the other enemy")
	assert_eq(e.witch.health, 39)
	assert_true(e.enemies[0].statuses.is_empty(), "both end with its turn")
	# Alone, Craving adds to its hit on itself.
	e = _engine([_attacker(3)], [K.card(0, [_tempt(), _craving(2)])])
	e.play_card(0)
	e.end_turn()
	assert_eq([e.witch.health, e.enemies[0].health], [39, 48])


## One random pick per action: every hit and debuff of the action go to the same second target; a dead one is picked
## again among the living others (itself when none is left).
func test_a_tempted_action_picks_one_second_target() -> void:
	var rend: EnemyData = K.enemy(50, [K.action([K.dmg(4), K.dmg(4), K.frail_fx(1, R.OPPONENT_FRONT)], R.OPPONENT_FRONT, "Rend")], "Rend")
	for seed: int in 8:
		var e: CombatEngine = _engine([rend, _idle(50, "B"), _idle(50, "C")], [K.card(0, [_tempt()])])
		e.tempt_rng.seed = seed
		e.play_card(0)
		e.end_turn()
		var hit: Array = e.enemies.slice(1).filter(func(c: Combatant) -> bool: return c.health < 50)
		assert_eq(hit.size(), 1, "seed %d: one target" % seed)
		assert_eq(hit[0].health, 50 - 4, "both hits on it")
		assert_eq(_applied(e, &"frail")[1].target, hit[0], "and the debuff")
	var e2: CombatEngine = _engine([_attacker(4, 50, 2), _idle(2, "Frail")], [K.card(0, [_tempt()])])
	e2.play_card(0)
	e2.end_turn()
	assert_eq(e2.enemies.size(), 1, "the first hit killed the other enemy")
	assert_eq(e2.enemies[0].health, 48, "the second hit picked again: itself")


func test_the_tempt_pick_never_touches_the_draw_rng_and_clones_repeat_it() -> void:
	var a: CombatEngine = _engine([_attacker(4), _idle(50, "B"), _idle(50, "C")], [K.card(0, [_tempt()])])
	var b: CombatEngine = _engine([_attacker(4), _idle(50, "B"), _idle(50, "C")], [K.card(0, [_tempt()])])
	a.play_card(0)
	b.play_card(0)
	b.enemies[0].remove_status_of(TemptStatus)
	var tempt_before: int = a.tempt_rng.state
	a.end_turn()
	b.end_turn()
	assert_ne(a.tempt_rng.state, tempt_before, "the pick used its own stream")
	assert_eq(a.rng.state, b.rng.state, "the draw stream is the same with and without a Tempted enemy")
	for seed: int in 6:
		var e: CombatEngine = _engine([_attacker(6), _idle(50, "B"), _idle(50, "C"), _idle(50, "D")], [K.card(0, [_tempt()])])
		e.tempt_rng.seed = seed
		e.play_card(0)
		var copy: CombatEngine = e.clone()
		e.end_turn()
		copy.end_turn()
		assert_eq(_healths(copy), _healths(e), "seed %d: the clone picks the same target" % seed)


func test_tempt_others_spares_the_aimed_enemy() -> void:
	var e: CombatEngine = _engine([_attacker(1), _attacker(1), _attacker(1)], [K.card(0, [_tempt(true)])])
	e.play_card(0, e.enemies[1])
	assert_eq(e.enemies.map(func(c: Combatant) -> bool: return c.is_tempted()), [true, false, true])


func test_a_tempt_is_paid_once_and_its_replay_tempts_for_free() -> void:
	var e: CombatEngine = _engine([_attacker(1), _attacker(1)], [K.card(0, [K.spend(2), K.paid(_tempt())]), K.card(1, [])])
	e.gain_moonlight(5)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.moonlight(), 3, "the replay kept its Moonlight")


## FR-6: a spender pays whenever it can, even when its paid effect changes nothing now.
func _use_intent() -> UseIntentEffect:
	var e := UseIntentEffect.new()
	e.times_per = N.SEQUENCE_CARD
	return e


## Rule (Slumber Party): once paid, the target uses its next action on a random other enemy, once per card in the sequence,
## at full strength plus Craving; the witch is not touched and its own turn still comes.
func test_a_target_uses_its_action_on_another_enemy_per_card() -> void:
	var party: CardData = K.card(1, [_tempt(), K.spend(4), K.paid(_use_intent())])
	assert_eq(party.get_rules_text(), "Tempt the enemy. Spend 4: it uses its next action on a random enemy, once per card in the sequence")
	var e: CombatEngine = _engine([_attacker(5), _idle()], [K.card(0, []), party])
	e.play_card(0)
	e.gain_moonlight(4)
	e.play_card(0)
	assert_eq([e.witch.health, _healths(e)], [40, [50, 50 - 2 * 5]], "two cards: two full hits on the other enemy")
	assert_true(e.enemies[0].is_tempted())
	e.end_turn()
	assert_eq([e.witch.health, _healths(e)], [40 - 2, [50, 40 - 2]], "its own Tempted turn still comes, at half")
	e = _engine([_attacker(5), _idle()], [party])
	e.play_card(0)
	assert_eq(_healths(e), [50, 50] as Array[int], "not paid: only the Tempt")
	e = _engine([_attacker(5), _idle()], [K.card(0, [_tempt(), _craving(2), _use_intent()])])
	e.play_card(0)
	assert_eq(_healths(e), [50, 50 - 7] as Array[int], "Craving adds to the hit")


func test_a_used_action_carries_debuffs_skips_block_and_hits_itself_when_alone() -> void:
	var mixed: EnemyData = K.enemy(50, [K.action([K.frail_fx(3), K.blk(4, R.SELF)])] as Array[EnemyActionData], "Mixed")
	var e: CombatEngine = _engine([mixed, _idle()], [K.card(0, [_use_intent()])])
	e.play_card(0)
	assert_eq(_applied(e, &"frail").map(func(ev: CombatEvent) -> Combatant: return ev.target), [e.enemies[1]])
	assert_eq(_applied(e, &"frail")[0].amount, 3, "the whole debuff")
	assert_eq(e.enemies[0].block, 0, "what is not aimed at the witch is skipped")
	e = _engine([_attacker(6, 5)], [K.card(0, [_use_intent()])])
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON, "alone it hits itself, and can die")


func test_craving_is_paid_even_with_nobody_tempted() -> void:
	var spark: CardData = K.card(0, [K.spend(4), K.paid(_craving(1, N.SEQUENCE_CARD))])
	var e: CombatEngine = _engine([_attacker(3), _attacker(1)], [spark])
	e.gain_moonlight(4)
	e.play_card(0)
	assert_eq(e.moonlight(), 0)
	# Tempt and Craving behind one gate: paid once, both fire on the replay too.
	e = _engine([_attacker(3), _attacker(1)], [_sweep(K.card(0, [K.spend(2), K.paid(_tempt()), K.paid(_craving(1))])), K.card(1, [])])
	e.gain_moonlight(4)
	e.play_card(0)
	e.play_card(0)
	assert_eq([e.moonlight(), e.enemies[1].find_status_of(CravingStatus).stacks], [2, 2])


func test_craving_scales_with_the_cards_in_the_sequence() -> void:
	var spark: CardData = _sweep(K.card(1, [K.dmg(1), K.spend(1), K.paid(_craving(1, N.SEQUENCE_CARD))]))
	var e: CombatEngine = _engine([_attacker(3), _attacker(1)], [K.card(0, [_tempt()]), spark])
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].find_status_of(CravingStatus).stacks, 2, "played second: 2 cards in the sequence")
	assert_eq(spark.get_rules_text(), "Sweep. Deal 1 damage to every enemy. Spend 1: Tempted enemies gain 1 Craving per card in the sequence")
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
