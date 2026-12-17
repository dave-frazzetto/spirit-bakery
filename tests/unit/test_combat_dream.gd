extends GutTest
## Dream deck rules (PRD dream-deck): held sequence cards, Wildcard, Afterimage, Sleep and Awakening, immunity,
## Charm, Echo, phase two, reactive block, cards added mid-fight, the attack bonus trait, mana gain. One broad test
## per rule on in-memory fixtures (combat_test_kit.gd); numbers come from the fixtures and the engine's own settings.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const T = CardEffect.Timing


func _idle(hp: int = 100, title: String = "Foe") -> EnemyData:
	return K.enemy(hp, [], title)


func _engine(foes: Array[EnemyData], hand: Array[CardData], settings: CombatSettings = null) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, hand, [], [], settings)
	e.mana = 99
	return e


func _healths(e: CombatEngine) -> Array[int]:
	var out: Array[int] = []
	for foe: Combatant in e.enemies:
		out.append(foe.health)
	return out


func _events(e: CombatEngine, type: CombatEvent.Type) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == type:
			out.append(ev)
	return out


func _ladder_only() -> CombatSettings:
	var s := CombatSettings.new()
	s.allow_same_cost = false
	s.allow_same_kind = false
	s.allow_descending = false
	s.allow_wildcard = true
	return s


## Rule: a played card stays in the sequence (so it cannot be drawn and replayed again this turn) and reaches the
## discard pile, in sequence order, only when the sequence breaks or clears at the end of the turn. No card is lost.
func test_played_cards_wait_in_the_sequence_until_it_breaks_or_clears() -> void:
	var c0: CardData = K.card(0, [K.dmg(1)])
	var c1: CardData = K.card(1, [K.dmg(1)])
	var c3: CardData = K.card(3, [K.dmg(1)])
	var e: CombatEngine = _engine([_idle()], [c0, c1, c3], _ladder_only())
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.discard_pile, [] as Array[CardData], "both cards wait in the sequence")
	assert_eq(K.cards_in_fight(e), 3)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "1 then 3 breaks")
	assert_eq(e.discard_pile, [c0, c1] as Array[CardData], "the broken sequence went to the discard pile, in order")
	assert_eq(e.sequence.entries.size(), 1)
	e.end_turn()
	assert_eq(e.sequence.entries.size(), 0)
	assert_eq(K.count_events(e, CombatEvent.Type.PILE_RESHUFFLED), 1, "the cleared sequence reached the discard pile")
	assert_true(e.hand.has(c0) and e.hand.has(c1) and e.hand.has(c3), "and was drawn again at the next turn start")
	assert_eq(K.cards_in_fight(e), 3)
	# A drawing card cannot draw itself back: it is in the sequence, not in the discard pile.
	var drawer: CardData = K.card(0, [K.draw(1)])
	e = _engine([_idle()], [drawer])
	e.play_card(0)
	assert_eq(e.hand.size(), 0, "nothing to draw: the played card is still in the sequence")
	assert_eq(K.cards_in_fight(e), 1)


## Rule: a Wildcard links to anything and anything links to it, so it restarts the cost ladder; switching Wildcard off in
## the settings makes it an ordinary card.
func test_wildcard_links_both_ways_and_restarts_the_ladder() -> void:
	var C := SequenceTracker.Combination
	var w: CardData = K.wild(0)
	var e: CombatEngine = _engine([_idle()], [K.card(2, []), w, K.card(4, []), K.card(5, [])], _ladder_only())
	e.play_card(0)
	assert_eq(e.preview_combinations(w), [C.WILDCARD] as Array[SequenceTracker.Combination], "2 then a wildcard 0")
	e.play_card(0)
	assert_eq(e.preview_combinations(e.hand[0]), [C.WILDCARD] as Array[SequenceTracker.Combination], "anything after it")
	e.play_card(0)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 0, "2, wildcard 0, 4, 5: the ladder restarted at 4")
	assert_eq(e.sequence.entries.size(), 4)
	assert_eq(e.preview_play(K.card(3, [])), CombatEngine.PlayPreview.BREAK, "after 5 the ladder needs a 6 again")
	var off: CombatSettings = _ladder_only()
	off.allow_wildcard = false
	e = _engine([_idle()], [K.card(2, []), K.wild(0)], off)
	e.play_card(0)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "Wildcard switched off")
	assert_eq(K.wild(1, [K.dmg(3)]).get_rules_text(), "Wildcard. Deal 3 damage")


## Rule: Afterimage effects fire only on the replays of their card, Always on
## every resolution; the rules text names the timing.
func test_afterimage_fires_only_on_replays() -> void:
	var first: CardData = K.card(0, [K.dmg(1), K.timed(K.dmg(100), T.AFTERIMAGE)])
	var e: CombatEngine = _engine([_idle(1000)], [first, K.card(1, []), K.card(2, [])])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 1000 - 1, "first resolution: Always only")
	e.play_card(0)
	assert_eq(e.enemies[0].health, 999 - (1 + 100), "replay: Always and Afterimage")
	e.play_card(0)
	assert_eq(e.enemies[0].health, 898 - (1 + 100), "every replay")
	assert_eq(first.get_rules_text(), "Deal 1 damage. Afterimage: Deal 100 damage")


## Rule: a sleeping enemy skips its next turn (TURN_SKIPPED) and keeps its intent for later; the Sleep expires at the end
## of that turn whatever its stacks (a replay only adds a stack); its intent shows no damage while it sleeps.
func test_a_sleeping_enemy_skips_its_turn_and_keeps_its_intent() -> void:
	var bite: EnemyActionData = K.action([K.dmg(5)], R.OPPONENT_FRONT, "Bite")
	var foe: EnemyData = K.enemy(50, [bite, K.action([K.dmg(9)], R.OPPONENT_FRONT, "Crush")])
	var e: CombatEngine = _engine([foe], [K.card(0, [K.sleep_fx()]), K.card(1, [])])
	var health: int = e.witch.health
	e.play_card(0)
	e.play_card(0)
	assert_true(e.enemies[0].is_asleep())
	assert_eq(e.enemies[0].statuses.size(), 1, "the replayed Sleep merged into one status")
	assert_eq(e.enemies[0].statuses[0].stacks, 2)
	assert_eq(e.intent_damage(e.enemies[0]), 0, "asleep: no damage shown")
	e.end_turn()
	assert_eq(e.witch.health, health, "it slept through its turn")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_SKIPPED), 1)
	assert_false(e.enemies[0].is_asleep(), "the Sleep wore off after one skipped turn")
	assert_eq(e.get_intent(e.enemies[0]), bite, "the intent was kept")
	e.end_turn()
	assert_eq(e.witch.health, health - 5, "awake: the kept intent")


## Rule: a hit on a sleeping enemy wakes it (WOKEN, the Sleep expires); only a hit with Rude Awakening adds its bonus
## (a plain hit just wakes it). Replays alternate: Sleep, hit and wake, Sleep again.
func test_a_hit_wakes_a_sleeping_enemy_with_the_awakening_bonus() -> void:
	var jab: CardData = K.card(1, [K.wake_dmg(4, 3)])
	var e: CombatEngine = _engine([_idle()], [K.card(0, [K.sleep_fx()]), jab, K.card(2, [K.sleep_fx()])])
	var bonus: int = 3
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - (4 + bonus), "the replayed Sleep, then the Awakening hit")
	assert_false(e.enemies[0].is_asleep())
	var woken: Array[CombatEvent] = _events(e, CombatEvent.Type.WOKEN)
	assert_eq(woken.size(), 1)
	assert_eq(woken[0].amount, bonus)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 2 * (4 + bonus), "sleep, wake with a bonus, sleep again")
	assert_true(e.enemies[0].is_asleep(), "ending the chain on a Sleep keeps it locked")
	assert_eq(K.count_events(e, CombatEvent.Type.WOKEN), 2)
	# A hit on an awake enemy has no bonus.
	e = _engine([_idle()], [jab])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 4, "awake: no Rude Awakening bonus")
	# A plain hit (no Rude Awakening) wakes a sleeper with no bonus.
	e = _engine([_idle()], [K.card(0, [K.sleep_fx()]), K.card(1, [K.dmg(4)])])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 4, "woken by a plain hit: no bonus")
	assert_false(e.enemies[0].is_asleep())


## Rule: an immune enemy (the EnemyData.immune_to trait, for example Restless: immune to Sleep) does not get the status:
## EFFECT_FAILED is recorded instead.
func test_immunity_blocks_sleep() -> void:
	var sleepless: EnemyData = _idle()
	sleepless.immune_to = [&"sleep"]
	var e: CombatEngine = _engine([sleepless], [K.card(0, [K.sleep_fx()])])
	e.play_card(0)
	assert_false(e.enemies[0].is_asleep())
	var failed: Array[CombatEvent] = _events(e, CombatEvent.Type.EFFECT_FAILED)
	assert_eq(failed.size(), 1)
	assert_true(failed[0].status is SleepStatus)


## Rule: a Sweep card's effects hit every living enemy; without Sweep the same card hits only the front enemy.
func test_sweep_hits_every_enemy() -> void:
	var plain: CardData = K.card(0, [K.dmg(3)])
	var swept: CardData = K.card(0, [K.dmg(3)])
	swept.sweep = true
	var e: CombatEngine = _engine([_idle(20, "A"), _idle(20, "B"), _idle(20, "C")], [plain, swept])
	e.play_card(0)
	assert_eq(_healths(e), [17, 20, 20] as Array[int], "a plain card hits the front enemy")
	e.play_card(0)
	assert_eq(_healths(e), [11, 17, 17] as Array[int], "the replayed plain card hits the front again, the Sweep card hits everyone")
	assert_true(swept.get_rules_text().begins_with("Sweep"), "the keyword shows on the card")


## Rule: on its turn a charmed enemy's attack hits the other enemies (alone, the Charm breaks and it attacks the witch); its
## intent shows no damage; the witch's cards still target it as an enemy; Charm lasts until the end of its next turn.
func test_a_charmed_enemy_attacks_the_other_enemies() -> void:
	var claw: EnemyData = K.enemy(20, [K.action([K.dmg(6)], R.OPPONENT_FRONT, "Claw")], "A")
	var poke: EnemyData = K.enemy(20, [K.action([K.dmg(1)], R.OPPONENT_FRONT, "Poke")], "B")
	var e: CombatEngine = _engine([claw, poke], [K.card(0, [K.charm_fx()]), K.card(1, [K.dmg(2)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_true(e.enemies[0].is_charmed())
	assert_eq(e.intent_damage(e.enemies[0]), 0, "a charmed enemy will not hit the witch")
	e.play_card(0)
	assert_eq(_healths(e), [18, 20] as Array[int], "the witch's card still hits the charmed front enemy")
	e.end_turn()
	assert_eq(_healths(e), [18, 14] as Array[int], "A clawed B")
	assert_eq(e.witch.health, health - 1, "only B hit the witch")
	assert_false(e.enemies[0].is_charmed(), "the Charm expired at the end of its turn")
	e.end_turn()
	assert_eq(e.witch.health, health - 1 - 6 - 1, "A fights the witch again")
	# Alone, it breaks free.
	e = _engine([K.enemy(20, [K.action([K.dmg(6)])])], [K.card(0, [K.charm_fx()])])
	health = e.witch.health
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies[0].health, 20, "a lone charmed enemy never hits itself")
	assert_eq(e.witch.health, health - 6, "it attacks the witch")
	# Its support stays on itself (never the witch) and cards it would add to her deck scatter.
	var junk: CardData = K.card(0, [K.dmg(1)], R.SELF, "Junk")
	var support: EnemyData = K.enemy(20, [K.action([K.blk(5, R.ALLY_ALL), K.add_cards(junk, 2, true)], R.SELF, "Shelter")])
	e = _engine([support, _idle(20, "Other")], [K.card(0, [K.charm_fx()])])
	e.play_card(0)
	e.end_turn()
	for ev: CombatEvent in _events(e, CombatEvent.Type.BLOCK_GAINED):
		assert_ne(ev.target, e.witch, "a charmed enemy's block never reaches the witch")
	assert_eq(_events(e, CombatEvent.Type.CARDS_ADDED).size(), 0, "a charmed enemy adds no cards")
	assert_eq(_events(e, CombatEvent.Type.EFFECT_FAILED).size(), 1, "its spores scatter")


## Rule: Turned Against (MirrorIntentEffect) deals the target's intended attack damage to it; nothing when it means no harm.
func test_mirror_intent_deals_the_intended_damage() -> void:
	var e: CombatEngine = _engine([K.enemy(20, [K.action([K.dmg(6)])])], [K.card(0, [MirrorIntentEffect.new()])])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 14)
	e = _engine([K.enemy(20, [K.action([K.blk(3)], R.SELF)])], [K.card(0, [MirrorIntentEffect.new()])])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 20)


## Rule: Echo makes earlier cards of the sequence resolve again at once, as replays (Afterimage effects fire): echo(1)
## the card just before it (Channel), echo(0) every card before it in order; with nothing before it nothing happens.
func test_echo_resolves_earlier_cards_again() -> void:
	var e: CombatEngine = _engine([_idle(1000)], [K.card(0, [K.dmg(1)]), K.card(1, [K.dmg(10)]), K.card(2, [K.echo(1)], R.SELF)])
	for i: int in 3:
		e.play_card(0)
	assert_eq(e.enemies[0].health, 1000 - 1 - (1 + 10) - (1 + 10 + 10), "the last play echoed the 10")
	var opener: CardData = K.card(0, [K.dmg(1), K.timed(K.dmg(100), T.AFTERIMAGE)])
	e = _engine([_idle(1000)], [opener, K.card(1, [K.dmg(10)]), K.card(2, [K.echo(0)], R.SELF)])
	for i: int in 3:
		e.play_card(0)
	assert_eq(e.enemies[0].health, 1000 - 1 - (101 + 10) - (101 + 10 + 101 + 10), "every card before it again, as replays")
	e = _engine([_idle()], [K.card(0, [K.echo(1)], R.SELF)])
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.ACTIVATION), 1, "nothing to echo: only its own resolution")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 0, "and no failure")


## Rule: Channel (echo(1)) stays finite and safe: next to Full Moon, after another Channel, after an Ethereal card (which
## never resolves again), and it echoes the previous PLAYER card, never an enemy entry.
func test_channel_is_safe_against_loops() -> void:
	var full_moon: CardData = K.card(1, [ReplaySequenceEffect.new()], R.SELF, "Full Moon")
	var channel: CardData = K.card(2, [K.echo(1)], R.SELF, "Channel")
	var e: CombatEngine = _engine([_idle(1000)], [K.card(0, [K.dmg(1)]), full_moon, channel])
	for i: int in 3:
		e.play_card(0)
	assert_false(e.is_over(), "Channel then echoes Full Moon, which does nothing inside an echo: no loop")
	# Hit 1 on: its play (1); Full Moon's play: replay (1) + Full Moon's replay (1); Channel's play: replay (1), Full Moon
	# replays it (1), Channel echoes Full Moon (nothing).
	assert_eq(e.enemies[0].health, 1000 - 5)
	var hit: CardData = K.card(0, [K.dmg(1)])
	e = _engine([_idle(1000)], [hit, K.card(1, [K.echo(1)], R.SELF), K.card(2, [K.echo(1)], R.SELF)])
	for i: int in 3:
		e.play_card(0)
	# Play 2: hit, Channel (hit again) = 2. Play 3: hit, Channel (hit), Channel (Channel -> hit) = 3.
	assert_eq(e.enemies[0].health, 1000 - 1 - 2 - 3, "a Channel of a Channel echoes once more, and stops")
	var ghost: CardData = K.card(0, [K.dmg(7)])
	ghost.ethereal = true
	e = _engine([_idle(1000)], [ghost, K.card(1, [K.echo(1)], R.SELF)])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 1000 - 7, "an Ethereal card resolves once, Channel or not")
	# An enemy entry right before it (enemy actions no longer sit in the sequence; set up by hand) is passed over.
	e = _engine([_idle(1000)], [K.card(0, [K.dmg(1)])])
	e.play_card(0)
	var foe: Combatant = e.enemies[0]
	e.sequence.entries.append(SequenceEntry.of_action(K.action([K.dmg(50, R.OPPONENT_FRONT)]), foe))
	var own: SequenceEntry = SequenceEntry.of_card(channel, e.witch)
	e.sequence.entries.append(own)
	var witch_hp: int = e.witch.health
	K.echo(1).apply(EffectContext.new(e, e.witch, R.SELF, own))
	assert_eq(e.witch.health, witch_hp, "the enemy action does not resolve")
	assert_eq(foe.health, 1000 - 1 - 1, "Channel reaches the player card before it")


## Rule: inside an echo a card echoes at most one earlier card, once: a card with two echoes (a merged Channel +
## Channel) doubles the echo on its own play, but each chain behind it stays a single line instead of branching.
func test_multi_echo_cards_do_not_branch_inside_an_echo() -> void:
	var cards: Array[CardData] = [K.card(0, [K.dmg(1)])]
	for cost: int in range(1, 8):
		cards.append(K.card(cost, [K.echo(1), K.echo(1)], R.SELF))
	var e: CombatEngine = _engine([_idle(100000)], cards)
	for i: int in cards.size():
		e.play_card(0)
	var plays: int = K.count_events(e, CombatEvent.Type.CARD_PLAYED)
	assert_eq(plays, cards.size(), "the whole chain was played")
	# Play k resolves entries 0..k; each entry j resolving at depth 0 starts two echo chains of at most j resolutions
	# each, so a play costs at most (k + 1)^2 activations (branching would grow as 2^k).
	var bound: int = 0
	for k: int in cards.size():
		for j: int in k + 1:
			bound += 1 + 2 * j
	assert_lte(K.count_events(e, CombatEvent.Type.ACTIVATION), bound, "bounded growth, no exponential branching")
	# Two-card check: the merged card's own play echoes the opener twice.
	e = _engine([_idle(1000)], [K.card(0, [K.dmg(1)]), K.card(1, [K.echo(1), K.echo(1)], R.SELF)])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 1000 - 1 - 1 - 2, "replay 1 + two echoes")


## Rule: at its phase two health share an enemy switches to its phase two action loop (from its first action), is
## cleansed of every status, and becomes immune to the phase two statuses.
func test_phase_two_switches_the_loop_cleanses_and_blocks_sleep() -> void:
	var ravage: EnemyActionData = K.action([K.dmg(7)], R.OPPONENT_FRONT, "Ravage")
	var queen: EnemyData = K.enemy(20, [K.action([K.dmg(1)], R.OPPONENT_FRONT, "Nibble")], "Queen")
	queen.phase_two_at = 0.5
	queen.phase_two_name = "Molts!"
	queen.phase_two_actions = [ravage]
	queen.phase_two_immune_to = [&"sleep"]
	queen.phase_two_cleanses = true
	var e: CombatEngine = _engine([queen], [K.card(0, [K.status_fx(-1, 3, R.OPPONENT_FRONT)]), K.card(1, [K.dmg(10)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.enemies[0].statuses.size(), 1)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 10)
	assert_eq(e.enemies[0].phase, 2)
	assert_eq(K.count_events(e, CombatEvent.Type.PHASE_CHANGED), 1)
	assert_eq(e.enemies[0].statuses.size(), 0, "cleansed")
	assert_eq(e.get_intent(e.enemies[0]), ravage, "the phase two loop starts at once")
	e.end_turn()
	assert_eq(e.witch.health, health - 7)
	e.hand = [K.card(0, [K.sleep_fx()])]
	e.play_card(0)
	assert_false(e.enemies[0].is_asleep(), "sleepless in phase two")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)
	# Phase two reached during its own action (Recoil hurts it): the new loop still starts at
	# its first action.
	var brute: EnemyData = K.enemy(12, [K.action([K.dmg(2)], R.OPPONENT_FRONT, "Smash")], "Brute")
	brute.phase_two_at = 0.5
	brute.phase_two_actions = [ravage, K.action([K.dmg(1)], R.OPPONENT_FRONT, "Poke")]
	var thorns := RecoilEffect.new()
	thorns.amount = 6
	e = _engine([brute], [K.card(0, [K.blk(2), thorns], R.SELF)])
	health = e.witch.health
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies[0].health, 6, "its stopped hit hurt it")
	assert_eq(e.enemies[0].phase, 2)
	assert_eq(e.get_intent(e.enemies[0]), ravage)
	e.end_turn()
	assert_eq(e.witch.health, health - 7)


## Rule: an enemy with block_per_card_resolved gains that block every time a player card resolves, replays included.
func test_block_per_card_resolved_counts_replays() -> void:
	var shell: EnemyData = _idle()
	shell.block_per_card_resolved = 2
	var e: CombatEngine = _engine([shell], [K.card(0, []), K.card(1, []), K.card(2, [])])
	for i: int in 3:
		e.play_card(0)
	assert_eq(e.enemies[0].block, 2 * (1 + 2 + 3), "six resolutions")


## Rule: enemy actions can add cards (Spores) to the witch's draw or discard pile; they exist for this fight only and
## the run's deck is never touched.
func test_added_cards_join_the_piles_for_this_fight_only() -> void:
	var spore: CardData = K.card(0, [K.dmg(2, R.SELF)], R.SELF, "Spore")
	var infest: EnemyActionData = K.action([K.add_cards(spore, 2, true)], R.OPPONENT_FRONT, "Infest")
	var lay: EnemyActionData = K.action([K.add_cards(spore, 1, false)], R.OPPONENT_FRONT, "Lay")
	var enc := EncounterData.new()
	enc.enemies = [K.enemy(50, [infest, lay])]
	var deck: Array[CardData] = [K.card(1, []), K.card(1, [])]
	var settings := CombatSettings.new()
	settings.auto_end_turn = false
	var e := CombatEngine.new()
	e.setup(enc, deck, 40, 40, 3, settings)
	e.start()
	e.end_turn()
	e.end_turn()
	var spores: int = 0
	for card: CardData in e.hand + e.draw_pile + e.discard_pile:
		if card == spore:
			spores += 1
	assert_eq(spores, 3)
	var added: Array[CombatEvent] = _events(e, CombatEvent.Type.CARDS_ADDED)
	assert_eq(added.size(), 2)
	assert_eq([added[0].text, added[0].amount, added[1].text, added[1].amount], ["draw", 2, "discard", 1])
	assert_eq(K.cards_in_fight(e), deck.size() + K.cards_added(e))
	assert_eq(deck.size(), 2, "the run's deck is untouched")
	assert_false(deck.has(spore))


## Rule: spores attach to a random card of the witch's deck without one (draw pile first, then the hand) as a fight-local
## copy; playing that card also resolves the spore once (not on replays); the card can still be sacrificed, and the spore
## falls off whenever the card goes to the discard pile. A charmed enemy's spores scatter.
func test_spores_attach_trigger_on_play_and_fall_off_on_discard() -> void:
	var spore: CardData = K.card(0, [K.dmg(2, R.SELF)], R.SELF, "Spore")
	var plain: CardData = K.card(1, [K.dmg(3)], R.OPPONENT_FRONT, "Plain")
	var filler: CardData = K.card(1, [], R.SELF, "Filler")
	var e: CombatEngine = K.engine([_idle()], [plain], [filler], [], _ladder_only())
	e.mana = 99
	e.attach_spores(spore, 5)
	assert_eq(_events(e, CombatEvent.Type.SPORE_ATTACHED).size(), 2, "one spore per card, until none is left")
	assert_true(e.draw_pile[0].is_spored(), "draw pile first")
	assert_true(e.hand[0].is_spored(), "then the hand")
	assert_eq(e.hand[0].without_spore(), plain)
	assert_false(plain.is_spored(), "the shared card is never changed")
	e.hand.append(K.card(2, [], R.SELF, "Two"))
	e.hand.append(K.card(1, [], R.SELF, "One"))
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.witch.health, health - 2, "playing the spored card triggers the spore")
	assert_eq(e.enemies[0].health, 100 - 3)
	e.play_card(0)
	assert_eq(e.witch.health, health - 2, "the replay does not trigger it again")
	assert_eq(_events(e, CombatEvent.Type.SPORE_TRIGGERED).size(), 1)
	e.play_card(0)
	assert_true(e.discard_pile.has(plain), "broken out of the sequence: discarded without its spore")
	for card: CardData in e.discard_pile:
		assert_false(card.is_spored())
	e.hand.append(e.draw_pile.pop_back())
	assert_true(e.sacrifice_card(e.hand.size() - 1), "a spored card can be sacrificed")
	assert_eq(e.witch.health, health - 2, "sacrificing does not trigger it")
	assert_true(e.discard_pile.has(filler), "sacrificed: discarded without its spore")
	# A charmed enemy's spores scatter.
	var infest: EnemyData = K.enemy(20, [K.action([K.spores(spore, 2)], R.OPPONENT_FRONT, "Infest")])
	e = _engine([infest, _idle(20, "Other")], [K.card(0, [K.charm_fx()])])
	e.draw_pile = [filler]
	e.play_card(0)
	e.end_turn()
	assert_eq(_events(e, CombatEvent.Type.SPORE_ATTACHED).size(), 0, "a charmed enemy attaches no spores")


## Rule (FR-8): the attack bonus trait (Swell) is permanent and adds up: every gain raises every later hit, it is not a
## status and never expires (ATTACK_BONUS_CHANGED carries the total).
func test_attack_bonus_is_permanent_and_adds_up() -> void:
	var gnaw: EnemyActionData = K.action([K.dmg(5), K.attack_bonus_fx(2)], R.OPPONENT_FRONT, "Gnaw")
	var e: CombatEngine = _engine([K.enemy(50, [gnaw])], [])
	var health: int = e.witch.health
	for i: int in 3:
		e.end_turn()
	assert_eq(e.witch.health, health - 5 - 7 - 9, "it hit harder every turn")
	assert_eq(e.enemies[0].attack_bonus, 6)
	assert_true(e.enemies[0].statuses.is_empty(), "a trait, not a status")
	assert_eq(e.intent_damage(e.enemies[0]), 5 + 6)
	var bonus_events: Array[CombatEvent] = _events(e, CombatEvent.Type.ATTACK_BONUS_CHANGED)
	assert_eq(bonus_events.size(), 3)
	assert_eq(bonus_events[2].amount, 6)


## Rule: GainMana adds to the pool on the player's turn, again on every replay.
func test_gain_mana() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(0, [K.mana(1)]), K.card(1, [])])
	e.mana = 1
	e.play_card(0)
	assert_eq(e.mana, 2)
	e.play_card(0)
	assert_eq(e.mana, 2, "paid 1, the replay gained 1 again")
