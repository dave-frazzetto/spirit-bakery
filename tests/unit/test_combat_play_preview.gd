extends GutTest
## CombatEngine.preview_play_outcome: the drag-over preview of a play (and its sequence replay) on a clone. One broad
## test per rule, so a redesign of a rule means editing one test. Numbers come from the fixtures (combat_test_kit.gd).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle(hp: int, title: String = "Foe") -> EnemyData:
	return K.enemy(hp, [K.action([K.blk(1, R.SELF)])], title)


func _snapshot(e: CombatEngine) -> String:
	var parts: PackedStringArray = [str(e.mana), str(e.turn), str(e.witch.health), str(e.witch.block), str(e.witch.statuses.size()),
		str(e.hand.size()), str(e.discard_pile.size()), str(e.draw_pile.size()), str(e.sequence.entries.size()),
		str(e.event_log.size()), str(e.rng.state), str(e.outcome), str(e.enemies.size())]
	for foe: Combatant in e.enemies:
		parts.append("%d/%d/%d/%d" % [foe.health, foe.block, foe.statuses.size(), foe.phase])
	for entry: SequenceEntry in e.sequence.entries:
		parts.append(str(entry.times_resolved))
	return "|".join(parts)


## Rule: the preview reports, per enemy and for the witch, what the play and its replay would do: damage, block lost,
## kills (an enemy dying to the replay is reported once and the new card hits the next one), the witch's block, heal,
## self damage and Sugar, and whether the fight would be won.
func test_preview_reports_the_play_outcome() -> void:
	# The first card (3 to the front) is in the sequence; the new card (4 to the front) extends it.
	var second: CardData = K.card(2, [K.dmg(4)])
	var e: CombatEngine = K.with_mana(K.engine([_idle(9, "Front"), _idle(20, "Back")], [K.card(1, [K.dmg(3)]), second]), 3)
	e.play_card(0)
	var front: Combatant = e.enemies[0]
	var back: Combatant = e.enemies[1]
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.card, second)
	assert_true(preview.extends_sequence)
	assert_eq(preview.enemies.size(), 2)
	var f: PlayOutcomePreview.EnemyOutcome = preview.outcome_for(front)
	assert_eq(f.enemy, front, "outcomes point at the real engine's combatants")
	assert_eq(f.health_lost, 6, "3 from the replay, then the new card's 4 take the last 3")
	assert_true(f.dies)
	assert_eq(f.health_after, 0)
	var b: PlayOutcomePreview.EnemyOutcome = preview.outcome_for(back)
	assert_eq([b.health_lost, b.health_after], [0, 20], "damage does not carry over to the next enemy")
	assert_false(b.dies)
	assert_eq(preview.kills(), 1)
	assert_false(preview.fight_won)
	# An enemy dying to the replay is reported once; the new card hits the new front.
	e = K.with_mana(K.engine([_idle(4), _idle(10)], [K.card(1, [K.dmg(2)]), K.card(1, [K.dmg(2)])]), 2)
	e.play_card(0)
	preview = e.preview_play_outcome(0)
	assert_eq(preview.kills(), 1)
	assert_true(preview.enemies[0].dies)
	assert_eq(preview.enemies[0].health_lost, 2)
	assert_false(preview.enemies[1].dies)
	assert_eq(preview.enemies[1].health_lost, 2)
	# Block lost, health lost capped by the health there is, fight won.
	e = K.with_mana(K.engine([_idle(5)], [K.card(1, [K.dmg(8)])]), 1)
	e.enemies[0].block = 2
	preview = e.preview_play_outcome(0)
	var foe: PlayOutcomePreview.EnemyOutcome = preview.enemies[0]
	assert_eq([foe.block_lost, foe.health_lost, foe.total_damage()], [2, 5, 7])
	assert_true(foe.dies)
	assert_true(preview.fight_won)
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING, "a winning preview leaves the real fight going")
	assert_eq(e.enemies[0].health, 5, "and the real enemy untouched")
	# The witch: block gained, heal, self damage on her new block, mana.
	var card: CardData = K.card(1, [K.blk(5), K.heal(4), K.dmg(2, R.SELF), K.mana(2)])
	e = K.with_mana(K.engine([_idle(30)], [card], [], [], null, 30), 1)
	preview = e.preview_play_outcome(0)
	assert_eq(preview.witch_block_gained, 5)
	assert_eq(preview.witch_healed, 4)
	assert_eq(preview.witch_block_lost, 2, "the self-damage hits her new block")
	assert_eq(preview.witch_health_lost, 0)
	assert_eq(preview.witch_block_after, 3)
	assert_eq(preview.witch_health_after, 30 + 4)
	assert_eq(preview.mana_gained, 2)
	assert_eq(preview.enemies[0].health_lost, 0)
	assert_false(preview.fight_lost)


## Rule: a play that is not legal (unaffordable, no such card) has no preview.
func test_unaffordable_or_illegal_play_has_no_preview() -> void:
	var e: CombatEngine = K.with_mana(K.engine([_idle(30)], [K.card(3, [K.dmg(1)])]), 2)
	assert_null(e.preview_play_outcome(0), "cost 3 with 2 mana")
	assert_null(e.preview_play_outcome(5), "no such hand card")
	assert_null(e.preview_play_outcome(-1))


## Rule: the preview never touches the real engine (state, events, rng, settings), stops at the play (no auto end of
## turn, no enemy turn), and the real play then does what it said.
func test_preview_never_touches_the_real_engine() -> void:
	var deck: Array[CardData] = []
	for i: int in 6:
		deck.append(K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "D%d" % i))
	var e: CombatEngine = K.with_mana(K.engine([_idle(40), _idle(40)], [K.card(0, [K.dmg(2)]), K.card(1, [K.dmg(3, R.OPPONENT_ALL), K.draw(2)])], deck), 3)
	e.play_card(0)
	var before: String = _snapshot(e)
	var hand_before: Array[CardData] = e.hand.duplicate()
	var draw_before: Array[CardData] = e.draw_pile.duplicate()
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_not_null(preview)
	assert_eq(_snapshot(e), before, "no state, event or RNG change")
	assert_eq(e.hand, hand_before)
	assert_eq(e.draw_pile, draw_before)
	var front: Combatant = e.enemies[0]
	var back: Combatant = e.enemies[1]
	var expect_front: int = front.health - preview.outcome_for(front).health_lost
	var expect_back: int = back.health - preview.outcome_for(back).health_lost
	e.play_card(0)
	assert_eq(front.health, expect_front)
	assert_eq(back.health, expect_back)
	# The last hand card: playing it for real ends the turn and the enemy hits back; the preview stops at the play.
	e = K.auto_end(K.with_mana(K.engine([K.enemy(30, [K.action([K.dmg(5)])])], [K.card(1, [K.dmg(1)])]), 1))
	preview = e.preview_play_outcome(0)
	assert_eq(preview.witch_health_lost, 0, "no enemy turn in the preview")
	assert_eq(preview.witch_health_after, e.witch.health)
	assert_true(e.settings.auto_end_turn, "the engine's settings are not changed")
	e.play_card(0)
	assert_eq(e.turn, 2, "the real play did end the turn")


## Rule (PRD new-moonlight-meter FR-23): the preview tells the meter right after the play and its replay, and whether the
## played card's spend gate would light: it pays from the meter as it is when played, before the replay fills it. A play that would end the turn by itself (no card left to play) still predicts
## the meter after the play, not the empty meter of the end of the turn.
func test_preview_predicts_the_meter_and_the_gate() -> void:
	var s := CombatSettings.new()
	s.allow_same_kind = false
	s.allow_descending = false
	s.allow_same_cost = false
	s.moonlight_cap = 99
	var first: CardData = K.card(0, [K.blk(1)], R.SELF, "First")
	var gain: int = s.moonlight_per_resolution
	var lit: CardData = K.card(1, [K.spend(gain), K.paid(K.blk(1))], R.SELF, "Lit")
	# The replay of First would cover this one, but it pays before the replay.
	var unlit: CardData = K.card(1, [K.spend(gain + 1), K.paid(K.blk(1))], R.SELF, "Unlit")
	var plain: CardData = K.card(1, [K.blk(1)], R.SELF, "Plain")
	var e: CombatEngine = K.with_mana(K.engine([_idle(50)], [first, lit, unlit, plain], [], [], s), 1)
	e.play_card(0)
	assert_eq(e.moonlight(), gain)
	# Each card of cost 1 extends the chain: the replay of First adds one gain, the card's own resolution another.
	var on_lit: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(on_lit.gate_state, SequenceEntry.GATE_LIT, "the meter covers the gate when Lit is played")
	assert_eq(on_lit.moonlight_after, gain * 2)
	var on_unlit: PlayOutcomePreview = e.preview_play_outcome(1)
	assert_eq(on_unlit.gate_state, SequenceEntry.GATE_UNLIT, "short when played: the replay's Moonlight comes too late")
	assert_eq(on_unlit.moonlight_after, gain * 3)
	assert_eq(e.preview_play_outcome(2).gate_state, SequenceEntry.GATE_NONE, "a plain card has no gate")
	# Alone in hand with auto end on, the real Lit play ends the turn and empties the meter; the preview does not.
	var solo: CombatEngine = K.auto_end(K.with_mana(K.engine([_idle(50)], [first, lit], [], [], s), 1))
	solo.play_card(0)
	var predicted: PlayOutcomePreview = solo.preview_play_outcome(0)
	solo.play_card(0)
	assert_gt(K.count_events(solo, CombatEvent.Type.TURN_AUTO_ENDED), 0, "the real play ended the turn by itself")
	assert_eq(predicted.moonlight_after, gain * 2, "the prediction is the meter right after the play")
