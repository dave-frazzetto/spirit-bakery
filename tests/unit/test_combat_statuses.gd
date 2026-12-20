extends GutTest
## Slice 3 statuses (SDD 6 FR-32): Frail on damage dealt and block gained (one status), Poison
## ticking at the end of the witch's turn, their intents and clones. In-memory fixtures only, never data values.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


## Rule: Frail cuts the block its owner gains by 10% per stack, rounded down (7 with Frail 2 -> 5.6 -> 5).
func test_frail_cuts_block_gained_rounded_down() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)], [K.card(0, [K.blk(7, R.SELF)], R.SELF)])
	e.witch.add_status(K.frail_status(), 2)
	e.play_card(0)
	assert_eq(e.witch.block, 5)


## Rule: one status cuts both numbers by the same percent per stack: Frail 2 takes 10 damage to 8 and 7 block to 5.
func test_frail_cuts_damage_and_block_alike() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)], [K.card(0, [K.dmg(10)])])
	e.witch.add_status(K.frail_status(), 2)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 30 - 8, "damage is cut")
	e = K.engine([K.enemy(30)], [K.card(0, [K.blk(7, R.SELF)], R.SELF)])
	e.witch.add_status(K.frail_status(), 2)
	e.play_card(0)
	assert_eq(e.witch.block, 5, "block is cut")


## Rule: block cut to nothing records no BLOCK_GAINED.
func test_frail_to_zero_records_nothing() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)], [K.card(0, [K.blk(3, R.SELF)], R.SELF)])
	e.witch.add_status(K.frail_status(), 10)
	e.play_card(0)
	assert_eq(e.witch.block, 0)
	assert_eq(K.count_events(e, CombatEvent.Type.BLOCK_GAINED), 0)


## Rule: Poison from an enemy ticks once at the end of the witch's next turn, ignoring block and Frail, then expires
## and does not tick again unless re-applied.
func test_poison_ticks_once_through_block_then_expires() -> void:
	var foe: EnemyData = K.enemy(50, [K.action([K.poison_fx(3)]), K.action([K.blk(1, R.SELF)])])
	var shield: CardData = K.card(0, [K.blk(5, R.SELF)], R.SELF)
	var e: CombatEngine = K.engine([foe], [], [shield, shield, shield, shield, shield, shield])
	e.end_turn()
	var health: int = e.witch.health
	assert_eq(e.witch.statuses.size(), 1, "poisoned")
	assert_true(e.witch.statuses[0] is PoisonStatus)
	e.hand = [shield]
	e.play_card(0)
	e.witch.add_status(K.frail_status(), 3)
	assert_eq(e.witch.health, health, "nothing during her turn")
	var log_start: int = e.event_log.size()
	e.end_turn()
	assert_eq(e.witch.health, health - 3, "loses its stacks, block does not absorb, Frail does not reduce")
	var tick: CombatEvent = null
	var expired: bool = false
	for ev: CombatEvent in e.event_log.slice(log_start):
		if ev.type == CombatEvent.Type.DAMAGE and ev.target == e.witch and ev.status is PoisonStatus:
			tick = ev
			assert_eq(ev.blocked, 0, "no block spent")
		if ev.type == CombatEvent.Type.STATUS_EXPIRED and ev.status is PoisonStatus:
			expired = true
	assert_not_null(tick, "the DAMAGE event carries the status")
	if tick != null:
		assert_eq(tick.amount, 3)
		assert_eq(tick.text, "Poison")
	assert_true(expired, "then it expires")
	assert_false(e.witch.statuses.any(func(s: StatusEffect) -> bool: return s is PoisonStatus), "gone")
	var after: int = e.witch.health
	e.end_turn()
	assert_eq(e.witch.health, after, "no tick without a new application")


## Rule: Poison is block-proof: the witch's block is untouched by the tick.
func test_poison_leaves_block_untouched() -> void:
	var e: CombatEngine = K.engine([K.enemy(50, [K.action([K.blk(1, R.SELF)])])])
	e.witch.add_status(K.poison_status(), 4)
	e.witch.block = 6
	var health: int = e.witch.health
	e._tick_status_damage(e.witch)
	assert_eq(e.witch.health, health - 4)
	assert_eq(e.witch.block, 6)


## Rule: Poison that kills the witch ends the fight LOST before any enemy acts.
func test_lethal_poison_ends_the_fight_before_enemies_act() -> void:
	var e: CombatEngine = K.engine([K.enemy(50, [K.action([K.dmg(5)])])], [], [], [], null, 2)
	e.witch.add_status(K.poison_status(), 3)
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)
	assert_eq(e.witch.health, 0)
	assert_eq(K.count_events(e, CombatEvent.Type.ENEMY_TURN_STARTED), 0, "no enemy turn")


## Rule: the intent shows the Poison an action puts on the witch, as a status part with its stacks.
func test_intent_poison_and_forecast() -> void:
	var e: CombatEngine = K.engine([K.enemy(30, [K.action([K.dmg(2), K.poison_fx(3)])])])
	var foe: Combatant = e.enemies[0]
	assert_eq(e.intent_poison(foe), 3)
	var parts: Array[IntentForecast.Part] = IntentForecast.parts(e, foe)
	assert_eq(parts[1].kind, &"poison")
	assert_eq(parts[1].amount, 3)
	assert_eq(parts[1].fallback_kind, IntentIconSet.DEBUFF)
	foe.add_status(K.sleep_status())
	assert_eq(e.intent_poison(foe), 0, "asleep: no poison reaches her")


## Rule: an intent part that applies a status carries that status's own art.
func test_intent_part_carries_the_status_icon() -> void:
	var poison: PoisonStatus = K.poison_status()
	poison.icon = ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	var effect: ApplyStatusEffect = K.apply(poison, R.OPPONENT_FRONT, 2)
	var e: CombatEngine = K.engine([K.enemy(30, [K.action([K.dmg(2), effect])])])
	var parts: Array[IntentForecast.Part] = IntentForecast.parts(e, e.enemies[0])
	assert_eq(parts[1].texture, poison.icon)


## Rule: Poison an enemy puts on itself is no threat to the witch.
func test_self_poison_is_not_intent_poison() -> void:
	var e: CombatEngine = K.engine([K.enemy(30, [K.action([K.poison_fx(3, R.SELF)])])])
	assert_eq(e.intent_poison(e.enemies[0]), 0)


## Rule: the block intent shows the Frail cut of whoever gains it.
func test_intent_block_honours_frail() -> void:
	var block: BlockEffect = K.blk(7, R.SELF)
	var e: CombatEngine = K.engine([K.enemy(30, [K.action([block])])])
	var foe: Combatant = e.enemies[0]
	assert_eq(e.intent_block(foe, block), 7)
	foe.add_status(K.frail_status(), 2)
	assert_eq(e.intent_block(foe, block), 5)
	assert_eq(IntentForecast.parts(e, foe)[0].amount, 5, "the forecast part matches")
	e.end_turn()
	assert_eq(e.enemies[0].block, 5, "and the real block matches the intent")


## Rule: block given to an ally is cut by the ally's Frail, not the giver's.
func test_frail_is_read_from_the_gainer() -> void:
	var block: BlockEffect = K.blk(10, R.ALLY_FRONT)
	var e: CombatEngine = K.engine([K.enemy(30, [K.action([block])]), K.enemy(30, [K.action([K.blk(1, R.SELF)])])])
	var giver: Combatant = e.enemies[0]
	var ally: Combatant = e.enemies[1]
	giver.add_status(K.frail_status(), 5)
	assert_eq(e.intent_block(giver, block), 10, "the giver's Frail does not matter")
	ally.add_status(K.frail_status(), 3)
	assert_eq(e.intent_block(giver, block), 7)


## Rule: clones copy Poison and Frail stacks, and the copies are independent.
func test_clone_copies_poison_and_frail_independently() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)])
	e.witch.add_status(K.poison_status(), 3)
	e.witch.add_status(K.frail_status(), 2)
	var copy: CombatEngine = e.clone()
	assert_eq(copy.witch.statuses.size(), 2)
	for s: StatusEffect in copy.witch.statuses:
		s.stacks += 5
	var stacks: Array[int] = []
	for s: StatusEffect in e.witch.statuses:
		stacks.append(s.stacks)
	stacks.sort()
	assert_eq(stacks, [2, 3] as Array[int], "the original is untouched")
	var frail: FrailStatus = null
	for s: StatusEffect in copy.witch.statuses:
		if s is FrailStatus:
			frail = s
	assert_not_null(frail)
	if frail != null:
		assert_eq(frail.percent_per_stack, K.frail_status().percent_per_stack, "the setting is copied")
