extends GutTest
## Sequence rules (PRD sequence-combinations, second-prototype-turn-flow): one broad test per rule, so a redesign of a
## rule means editing one test. Numbers come from the fixtures (combat_test_kit.gd) and each test's own CombatSettings.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const A := CardData.Kind.ATTACK
const D := CardData.Kind.DEFENSE
const U := CardData.Kind.UTILITY


func _idle() -> EnemyData:
	return K.enemy(100)


## A card of [param kind] dealing [param damage] to the front enemy.
func _c(cost: int, kind: CardData.Kind, damage: int = 1) -> CardData:
	return K.card(cost, [K.dmg(damage)], R.OPPONENT_FRONT, "", kind)


## Engine with [param cards] in hand and plenty of mana.
func _engine(cards: Array[CardData], settings: CombatSettings = null) -> CombatEngine:
	var e: CombatEngine = K.engine([_idle()], [], [], [], settings)
	e.hand = cards.duplicate()
	e.mana = 99
	return e


## Plays every card of [param cards] in order; returns the engine.
func _play_all(cards: Array[CardData], settings: CombatSettings = null) -> CombatEngine:
	var e: CombatEngine = _engine(cards, settings)
	for i: int in cards.size():
		assert_true(e.play_card(0))
	return e


## How many times playing [param cards] in order broke the sequence.
func _breaks(cards: Array[CardData], settings: CombatSettings = null) -> int:
	return K.count_events(_play_all(cards, settings), CombatEvent.Type.SEQUENCE_BROKEN)


func _last_event(e: CombatEngine, type: CombatEvent.Type) -> CombatEvent:
	var found: CombatEvent = null
	for ev: CombatEvent in e.event_log:
		if ev.type == type:
			found = ev
	return found


func _settings(ascending: bool = true, descending: bool = false, same_cost: bool = true, same_kind: bool = true, step: int = 1) -> CombatSettings:
	var s := CombatSettings.new()
	s.allow_ascending = ascending
	s.allow_descending = descending
	s.allow_same_cost = same_cost
	s.allow_same_kind = same_kind
	s.max_cost_step = step
	return s


## Rule: a linking card extends the sequence and the whole sequence replays; the new card resolves once, and replays
## are flagged in the activation events.
func test_linking_card_extends_and_replays_the_whole_sequence() -> void:
	var e: CombatEngine = _engine([_c(0, A, 2), _c(1, D, 3), _c(2, U, 5)])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 2, "the first card resolves once")
	assert_eq(K.count_events(e, CombatEvent.Type.ACTIVATION), 1)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 98 - (2 + 3), "replay of the first card, then the new one")
	e.play_card(0)
	assert_eq(e.enemies[0].health, 93 - (2 + 3 + 5))
	assert_eq(e.sequence.entries.size(), 3)
	assert_eq(e.sequence.last_player_cost(), 2)
	var flags: Array[bool] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.ACTIVATION:
			flags.append(ev.replay)
	assert_eq(flags, [false, true, false, true, true, false] as Array[bool])


## Rule: a card that links to nothing (a step up too big, any drop, another colour) breaks the sequence; only the new
## card resolves and starts a new sequence.
func test_non_linking_card_breaks_and_starts_a_new_sequence() -> void:
	var last: CardData = _c(1, U, 10)
	var e: CombatEngine = _engine([_c(1, D), _c(2, U), _c(3, A), last, _c(3, A, 7)])
	for i: int in 3:
		e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "3 then a drop to 1 in another colour")
	assert_eq(e.preview_combinations(e.hand[0]), [] as Array[SequenceTracker.Combination])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 1 - 2 - 3 - 10, "after the break only the new card resolved")
	assert_eq(e.sequence.entries.size(), 1)
	assert_eq(e.sequence.entries[0].card, last)
	assert_eq(_last_event(e, CombatEvent.Type.SEQUENCE_BROKEN).entries_removed.size(), 3)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 2, "1 then 3 in another colour: a step too big")
	assert_eq(e.enemies[0].health, 84 - 7)


## Rule: the link types follow CombatSettings (same cost, same colour, ascending by the cost step, descending off unless
## switched on, each switchable off); only the previous player card matters, links mix freely, a clone keeps them.
func test_link_types_follow_the_combat_settings() -> void:
	var C := SequenceTracker.Combination
	assert_eq(_breaks([_c(0, A), _c(1, D), _c(2, U)]), 0, "ascending")
	assert_eq(_breaks([_c(2, A), _c(2, D), _c(2, U), _c(2, A)]), 0, "same cost")
	assert_eq(_breaks([_c(5, D), _c(0, D), _c(3, D)]), 0, "same colour, any cost")
	# up, same cost, colour (down), colour jump up, up, same cost, colour jump down
	assert_eq(_breaks([_c(1, A), _c(2, D), _c(2, U), _c(1, U), _c(4, U), _c(5, D), _c(5, A), _c(0, A)]), 0, "links mix freely")
	assert_eq(_breaks([_c(1, A), _c(3, D), _c(5, U)], _settings(true, false, true, true, 2)), 0, "cost step 2 widens ascending")
	# Descending: off in a fresh CombatSettings, replays the whole sequence when switched on.
	assert_false(CombatSettings.new().allow_descending)
	assert_eq(_breaks([_c(3, A), _c(2, D)]), 1, "descending off")
	var e: CombatEngine = _play_all([_c(3, A, 5), _c(2, D, 3), _c(1, U, 2)], _settings(true, true))
	assert_eq(e.enemies[0].health, 100 - 5 - (5 + 3) - (5 + 3 + 2), "descending on")
	# Each link type can be switched off.
	assert_eq(_breaks([_c(1, A), _c(2, D)], _settings(false)), 1, "ascending off")
	assert_eq(_breaks([_c(2, A), _c(2, D)], _settings(true, false, false)), 1, "same cost off")
	assert_eq(_breaks([_c(0, A), _c(4, A)], _settings(true, false, true, false)), 1, "same colour off")
	var none: CombatSettings = _settings(false, false, false, false)
	none.allow_wildcard = false
	assert_eq(none.allowed_combinations().size(), 0)
	assert_eq(_breaks([_c(1, A), _c(1, A)], none), 1, "nothing allowed: every second card breaks")
	# Only the previous player card matters.
	e = _play_all([_c(1, A), _c(2, D)])
	assert_eq(e.preview_combinations(_c(3, D)), [C.ASCENDING, C.SAME_KIND] as Array[SequenceTracker.Combination])
	assert_eq(e.preview_combinations(_c(2, U)), [C.SAME_COST] as Array[SequenceTracker.Combination])
	assert_eq(e.preview_play(_c(0, A)), CombatEngine.PlayPreview.BREAK, "the first card's colour no longer counts")
	assert_eq(_engine([]).preview_play(_c(4, U)), CombatEngine.PlayPreview.EXTEND, "anything starts an empty sequence")
	# Linking costs stay inside the card cost range.
	e = _play_all([_c(0, A)])
	assert_eq(e.sequence.linking_costs(SequenceTracker.last_player_in(e.sequence.entries)), [0, 1] as Array[int])
	e = _play_all([_c(5, A)])
	assert_eq(e.sequence.linking_costs(SequenceTracker.last_player_in(e.sequence.entries)), [5] as Array[int])
	# A clone keeps the settings.
	var copy: CombatEngine = K.engine([_idle()], [], [], [], _settings(true, false, true, false, 3)).clone()
	assert_false(copy.sequence.allowed.has(C.SAME_KIND))
	assert_eq(copy.sequence.cost_step, 3)


## Rule: playing pays the cost and the card waits in the sequence (it reaches the discard pile when the sequence
## clears or breaks, see test_combat_dream); an unaffordable card cannot be played; a sacrificed card gives mana, goes
## straight to the discard pile and never enters the sequence.
func test_playing_pays_and_sacrifices_stay_out_of_the_sequence() -> void:
	var c: CardData = _c(2, A)
	var e: CombatEngine = K.engine([_idle()], [c])
	e.mana = 3
	assert_true(e.play_card(0))
	assert_eq(e.mana, 1)
	assert_eq(e.hand.size(), 0)
	assert_eq(e.discard_pile, [] as Array[CardData], "the played card waits in the sequence")
	assert_eq(e.sequence.entries[0].card, c)
	e.hand = [_c(2, A, 9)]
	assert_false(e.can_play(0))
	assert_false(e.play_card(0))
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.UNAFFORDABLE)
	assert_eq(e.hand.size(), 1)
	var sacrificed: CardData = e.hand[0]
	assert_true(e.sacrifice_card(0))
	assert_eq(e.mana, 1 + e.settings.sacrifice_mana)
	assert_eq(e.sequence.entries.size(), 1, "only the played card")
	assert_eq(e.discard_pile, [sacrificed] as Array[CardData], "sacrificed straight to the discard pile")
	assert_eq(e.enemies[0].health, 99, "the sacrificed card did nothing")


## Rule: the sequence clears at the end of the player turn (no clear event when empty); any card starts the next one.
func test_sequence_clears_at_end_of_player_turn() -> void:
	var e: CombatEngine = K.engine([_idle()], [])
	e.end_turn()
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_CLEARED), 0, "empty sequence: no clear")
	e.hand = [_c(2, A), _c(3, A)]
	e.mana = 99
	e.play_card(0)
	e.play_card(0)
	e.end_turn()
	assert_eq(e.sequence.entries.size(), 0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_CLEARED), 1)
	assert_eq(_last_event(e, CombatEvent.Type.SEQUENCE_CLEARED).entries_removed.size(), 2)
	e.hand = [_c(0, U)]
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "3 attack then 0 utility would break")
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 0)


## Rule: each enemy's action resolves once per enemy turn, outside the sequence; its activation event carries the action.
func test_enemy_actions_resolve_once_per_turn_outside_the_sequence() -> void:
	var slam: EnemyActionData = K.action([K.dmg(4)], R.OPPONENT_FRONT, "Slam")
	var e: CombatEngine = K.engine([K.enemy(100, [slam]), K.enemy(100, [slam])], [_c(0, A, 2)])
	var start: int = e.witch.health
	e.play_card(0)
	e.take_events()
	e.end_turn()
	assert_eq(e.witch.health, start - 2 * 4, "each enemy acted once")
	assert_eq(e.enemies[0].health, 98, "the player's card did not replay on the enemy turn")
	assert_eq(e.sequence.entries.size(), 0)
	var activations: int = 0
	for ev: CombatEvent in e.take_events():
		assert_ne(ev.type, CombatEvent.Type.ENTRY_ADDED, "enemies add no entry")
		if ev.type == CombatEvent.Type.ACTIVATION:
			activations += 1
			assert_eq(ev.action, slam)
			assert_eq(ev.entry_index, -1)
			assert_false(ev.replay)
		if ev.type == CombatEvent.Type.DAMAGE:
			assert_eq(ev.entry_index, -1)
	assert_eq(activations, 2)
	e.hand = [_c(0, A, 2), _c(0, A, 2)]
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.witch.health, start - 8, "extending the sequence never replays an enemy action")
	assert_eq(e.enemies[0].health, 98 - 2 - 4)
	e.end_turn()
	assert_eq(e.witch.health, start - 16, "once per turn, no replays across turns")


func test_take_events_returns_only_new_events() -> void:
	var e: CombatEngine = K.engine([_idle()], [_c(0, A)])
	e.take_events()
	e.play_card(0)
	var fresh: Array[CombatEvent] = e.take_events()
	assert_gt(fresh.size(), 0)
	assert_eq(e.take_events().size(), 0)
