class_name CombatEngine
extends RefCounted
## The combat rules (SDD 7, 11.1): node-free, instant, deterministic for a seed. Scenes drive it with
## [method play_card], [method sacrifice_card] and [method end_turn] and play back the recorded events.
## See features/combat/README.md for the full API.

enum Outcome { ONGOING, WON, LOST }
enum Phase { PLAYER_TURN, ENEMY_TURN, OVER }
enum PlayPreview { EXTEND, BREAK, UNAFFORDABLE }

var settings: CombatSettings
var rng := RandomNumberGenerator.new()
var encounter: EncounterData

var witch: Combatant
## Living enemies, front to back. Dead enemies leave the list so the others shift forward.
var enemies: Array[Combatant] = []
## Enemies that died, in order of death (kept so the view can finish their animation).
var fallen: Array[Combatant] = []
var sequence: SequenceTracker
## The enemy the witch's plays aim at (PRD dream-deck "chain aim"): OPPONENT_FRONT effects of her cards hit it on
## every resolution of the replay. Starts on the front enemy, changes when a play aims elsewhere and persists across
## plays and turns; when it dies it falls back to the front enemy. Null only when no enemy is alive.
## Read it through [method aimed_enemy] (that also covers a dead aim mid-resolution).
var aim: Combatant = null
var queue := ActionQueue.new()
## The witch's permanent bonuses for this fight (lit familiar stars; [member CombatRequest.witch_passives]), applied
## by [method start]: block at the first turn and a [SequenceMightStatus]. Null = none. Set it before [method start].
var witch_passives: WitchPassives = null

var draw_pile: Array[CardData] = []
var hand: Array[CardData] = []
var discard_pile: Array[CardData] = []
var mana: int = 0
## Player turns started so far (1 during the first player turn).
var turn: int = 0
var outcome: Outcome = Outcome.ONGOING
var phase: Phase = Phase.PLAYER_TURN
## Effect draws used since the last player turn started (see CombatSettings.max_effect_draws_per_turn).
var effect_draws_this_turn: int = 0
## Player turns in a row that ended by themselves at their start, with no play, sacrifice or End Turn since
## (loop guard: only one such turn is skipped per player action, so a hand that can never play cannot spin the fight).
var idle_auto_ends: int = 0

## Full event log since the fight started.
var event_log: Array[CombatEvent] = []
var _read_cursor: int = 0


## Builds an engine from a request and starts the fight. Settings default to `data/combat/combat_settings.tres`.
static func from_request(request: CombatRequest, combat_settings: CombatSettings = null) -> CombatEngine:
	var engine := CombatEngine.new()
	engine.setup_from_request(request, combat_settings)
	engine.start()
	return engine


## Prepares state from a request without starting (no events yet): [method setup] plus the request's
## [member CombatRequest.witch_passives]. Call [method start] next (the combat scene builds its views in between).
func setup_from_request(request: CombatRequest, combat_settings: CombatSettings = null) -> void:
	setup(request.encounter, request.deck, request.health, request.max_health, request.rng_seed, combat_settings)
	witch_passives = request.witch_passives


## Prepares state without starting (no events yet). Call [method start] next.
func setup(enc: EncounterData, deck: Array[CardData], health: int, max_health: int, rng_seed: int = -1, combat_settings: CombatSettings = null) -> void:
	settings = combat_settings if combat_settings != null else load_default_settings()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	encounter = enc
	witch = Combatant.make_witch(health, max_health)
	sequence = SequenceTracker.from_settings(settings)
	if enc != null:
		for data: EnemyData in enc.enemies:
			enemies.append(Combatant.make_enemy(data))
	draw_pile = deck.duplicate()
	_shuffle(draw_pile)


static func load_default_settings() -> CombatSettings:
	var path := "res://data/combat/combat_settings.tres"
	if ResourceLoader.exists(path):
		return load(path) as CombatSettings
	return CombatSettings.new()


## Starts the fight: the witch's passive status, encounter start effects, intents, then the first player turn
## (where the passive start block is gained).
func start() -> void:
	record(CombatEvent.make(CombatEvent.Type.FIGHT_STARTED))
	if enemies.is_empty():
		_end_fight(Outcome.WON)
		return
	_set_aim(enemies[0])
	_apply_sequence_might()
	var start_ctx := EffectContext.new(self, enemies[0], Targeting.Rule.OPPONENT_FRONT)
	for effect: CardEffect in encounter.start_effects:
		if outcome == Outcome.ONGOING and effect != null:
			effect.apply(start_ctx)
	for enemy: Combatant in enemies:
		_record_intent(enemy)
	if outcome == Outcome.ONGOING:
		_start_player_turn()


#region Player actions
## Plays the hand card at [param hand_index]. The card enters the sequence and stays there until the sequence
## breaks or clears (only then does it go to the discard pile, so it cannot be redrawn and replayed in the same
## turn; PRD dream-deck). It enters (extending it when this card links to the last player entry by some combination, see
## [SequenceTracker], otherwise breaking it and starting a new one). Then the WHOLE sequence replays in
## order; the new entry resolves once, as part of that replay (not twice). [param target] aims the play (and so
## the whole replay) at that living enemy; null keeps the current [member aim]. Returns false when the play is
## illegal (cannot pay, or [param target] is not a living enemy).
func play_card(hand_index: int, target: Combatant = null) -> bool:
	if not can_play(hand_index) or not can_aim(target):
		return false
	var card: CardData = hand[hand_index]
	hand.remove_at(hand_index)
	mana -= card.cost
	var played := CombatEvent.make(CombatEvent.Type.CARD_PLAYED)
	played.source = witch
	played.card = card
	played.hand_index = hand_index
	played.amount = card.cost
	played.target = target if target != null else aimed_enemy()
	record(played)
	if target != null:
		_set_aim(target)
	_record_mana()
	if card.is_spored():
		_trigger_spore(card)
		if outcome != Outcome.ONGOING:
			return true
	if not sequence.would_extend(card):
		var removed: Array[SequenceEntry] = sequence.break_sequence()
		_discard_entries(removed)
		var broke := CombatEvent.make(CombatEvent.Type.SEQUENCE_BROKEN)
		broke.card = card
		broke.entries_removed = removed
		broke.text = "%s (cost %d) does not link to the last card" % [card.display_name, card.cost]
		record(broke)
	var entry: SequenceEntry = SequenceEntry.of_card(card, witch)
	_add_entry(entry)
	_replay_all()
	idle_auto_ends = 0
	_auto_end_if_stuck(false)
	return true


## Sacrifices the hand card: it goes to the discard pile and gives the flat
## [member CombatSettings.sacrifice_mana] (every card gives the same). Sacrificed cards do not enter the sequence.
func sacrifice_card(hand_index: int) -> bool:
	if not can_sacrifice(hand_index):
		return false
	var card: CardData = hand[hand_index]
	hand.remove_at(hand_index)
	_discard(card)
	mana += settings.sacrifice_mana
	var event := CombatEvent.make(CombatEvent.Type.CARD_SACRIFICED)
	event.source = witch
	event.card = card
	event.hand_index = hand_index
	event.amount = settings.sacrifice_mana
	record(event)
	_record_mana()
	idle_auto_ends = 0
	_auto_end_if_stuck(false)
	return true


## Ends the player turn: unused mana is lost (the pool refills to [member CombatSettings.mana_per_turn] next turn), the sequence clears, every living enemy acts front to back
## (its action resolves once, outside the sequence), then the next player turn starts (unless the fight ended).
## Pressing it counts as a player action for the auto end loop guard (see [member idle_auto_ends]).
func end_turn() -> void:
	idle_auto_ends = 0
	_end_turn()


## The end of turn itself; the engine calls this directly when [member CombatSettings.auto_end_turn] fires.
func _end_turn() -> void:
	if not _is_player_turn():
		return
	if mana > 0:
		var lost := CombatEvent.make(CombatEvent.Type.MANA_LOST)
		lost.amount = mana
		record(lost)
		mana = 0
		_record_mana()
	if not sequence.entries.is_empty():
		var cleared := CombatEvent.make(CombatEvent.Type.SEQUENCE_CLEARED)
		cleared.entries_removed = sequence.break_sequence()
		_discard_entries(cleared.entries_removed)
		cleared.text = "Turn over: the sequence clears"
		record(cleared)
	phase = Phase.ENEMY_TURN
	record(CombatEvent.make(CombatEvent.Type.ENEMY_TURN_STARTED))
	for enemy: Combatant in enemies.duplicate():
		if outcome != Outcome.ONGOING:
			break
		if enemy.is_alive():
			_enemy_act(enemy)
	if outcome == Outcome.ONGOING:
		_start_player_turn()
#endregion


#region Queries
func is_over() -> bool:
	return outcome != Outcome.ONGOING


func can_play(hand_index: int) -> bool:
	return _is_player_turn() and hand_index >= 0 and hand_index < hand.size() and hand[hand_index].cost <= mana


## Whether a play may aim at [param target]: null (keep the aim) or a living enemy (a charmed one too).
func can_aim(target: Combatant) -> bool:
	return target == null or enemies.has(target)


## The enemy the witch's front-targeted effects hit right now: [member aim] while it lives, else the front enemy
## (null when none is left).
func aimed_enemy() -> Combatant:
	if aim != null and enemies.has(aim):
		return aim
	return enemies[0] if not enemies.is_empty() else null


## Any hand card may be sacrificed during the player turn (for [member CombatSettings.sacrifice_mana]), even when
## it does not help: the player decides; [method has_playable_card] only decides when the turn ends by itself.
## Never while [method sacrifice_unlocked] is false.
func can_sacrifice(hand_index: int) -> bool:
	return sacrifice_unlocked() and _is_player_turn() and hand_index >= 0 and hand_index < hand.size()


## Whether this fight allows sacrificing at all: the witch's passives say so (a lit star unlocks it, ADR
## substance-lights-the-familiar-stars); a fight without passives (the prologue, the combat test) is unrestricted.
func sacrifice_unlocked() -> bool:
	return witch_passives == null or witch_passives.sacrifice_unlocked


## What playing [param card] would do right now.
func preview_play(card: CardData) -> PlayPreview:
	if card.cost > mana:
		return PlayPreview.UNAFFORDABLE
	return PlayPreview.EXTEND if sequence.would_extend(card) else PlayPreview.BREAK


## The combinations linking [param card] to the last player entry (empty when it would break the sequence,
## or when there is no player entry yet).
func preview_combinations(card: CardData) -> Array[SequenceTracker.Combination]:
	return sequence.combinations_with(card)


## What playing the hand card at [param hand_index] would do right now, for the drag-over preview: the play
## and the whole sequence replay run on a [method clone] (this engine, its event log and its RNG are untouched)
## and stop at the end of the play (no auto end turn, no enemy turn). [param target] aims the play as in
## [method play_card] (null = the current aim). Null when the card cannot be played now or the target is not a
## living enemy.
func preview_play_outcome(hand_index: int, target: Combatant = null) -> PlayOutcomePreview:
	if not can_play(hand_index) or not can_aim(target):
		return null
	var sim: CombatEngine = clone()
	var own_settings: CombatSettings = settings.duplicate() as CombatSettings
	own_settings.auto_end_turn = false
	sim.settings = own_settings
	return PlayOutcomePreview.build(self, sim, hand_index, target)


## Whether some hand card can still be played this turn: its cost is covered by the current mana plus the
## flat mana from sacrificing every OTHER hand card (none while sacrificing is locked). When false only pointless
## sacrifices are left.
func has_playable_card() -> bool:
	var from_others: int = settings.sacrifice_mana * maxi(0, hand.size() - 1) if sacrifice_unlocked() else 0
	for card: CardData in hand:
		if card.cost <= mana + from_others:
			return true
	return false


## All legal player actions. END_TURN is always included while the fight is ongoing (no soft lock). Every playable
## card gives a PLAY that keeps the aim (target null) and, only when aiming changes something (see
## [method aim_matters]), one PLAY aimed at each other living enemy.
func legal_actions() -> Array[CombatAction]:
	var out: Array[CombatAction] = []
	if not _is_player_turn():
		return out
	var current: Combatant = aimed_enemy()
	for i: int in hand.size():
		if can_play(i):
			out.append(CombatAction.make(CombatAction.Type.PLAY, i))
			if aim_matters(hand[i]):
				for enemy: Combatant in enemies:
					if enemy != current:
						out.append(CombatAction.make(CombatAction.Type.PLAY, i, enemy))
		if can_sacrifice(i):
			out.append(CombatAction.make(CombatAction.Type.SACRIFICE, i))
	out.append(CombatAction.make(CombatAction.Type.END_TURN))
	return out


## Whether a play of [param card] can be aimed at another enemy: more than one enemy is alive and the card itself hits
## a single enemy ([method CardData.hits_aimed_enemy]). Cards that target no enemy (block, draw, self buffs) and
## Sweep cards just play and keep the current aim (owner decision: no aim arrow for them).
func aim_matters(card: CardData) -> bool:
	return enemies.size() >= 2 and card.hits_aimed_enemy()


## The action [param enemy] will perform on its next turn (its intent).
func get_intent(enemy: Combatant) -> EnemyActionData:
	return enemy.next_action()


## Damage the enemy's intent would deal to the witch right now (its current statuses included, before block).
## 0 while it is asleep or charmed (its next turn does not hit the witch).
func intent_damage(enemy: Combatant) -> int:
	var action: EnemyActionData = enemy.next_action()
	if action == null or enemy.is_asleep() or enemy.is_charmed():
		return 0
	var total: int = 0
	for effect: CardEffect in action.effects:
		var dmg: DamageEffect = effect as DamageEffect
		if dmg != null:
			total += witch.modify_incoming(enemy.modify_outgoing(dmg.amount))
	return total


func all_combatants() -> Array[Combatant]:
	var out: Array[Combatant] = [witch]
	out.append_array(enemies)
	return out


## The source's opponents. A charmed enemy fights for the witch: its opponents are the other living enemies, or
## itself when it is the only one left (it sleepwalks into a wall; PRD dream-deck).
func opponents_of(source: Combatant) -> Array[Combatant]:
	if source.is_witch:
		return enemies
	var out: Array[Combatant] = []
	if source.is_charmed():
		for enemy: Combatant in enemies:
			if enemy != source:
				out.append(enemy)
		if out.is_empty() and source.is_alive():
			out.append(source)
		return out
	if witch.is_alive():
		out.append(witch)
	return out


## The source's allies (itself included). A charmed enemy only retargets its attacks (owner decision, PRD
## dream-deck): its support (block, heal, buffs) stays on itself and never reaches the witch or its old allies.
func allies_of(source: Combatant) -> Array[Combatant]:
	if source.is_witch:
		return [witch]
	if source.is_charmed():
		return [source]
	return enemies


func make_result() -> CombatResult:
	var result := CombatResult.new()
	result.won = outcome == Outcome.WON
	result.health = witch.health
	result.turns = turn
	return result


## Events recorded since the previous call (for the presentation to play back).
func take_events() -> Array[CombatEvent]:
	var fresh: Array[CombatEvent] = event_log.slice(_read_cursor)
	_read_cursor = event_log.size()
	return fresh
#endregion


#region Called by effects through EffectContext
func record(event: CombatEvent) -> void:
	event_log.append(event)


## Removes a dead enemy and ends the fight when it was the last one.
## A dead witch ends the fight as LOST at once.
func handle_death(who: Combatant) -> void:
	if who.is_witch:
		_end_fight(Outcome.LOST)
		return
	enemies.erase(who)
	fallen.append(who)
	var died := CombatEvent.make(CombatEvent.Type.ENEMY_DIED)
	died.target = who
	record(died)
	if who == aim:
		_set_aim(enemies[0] if not enemies.is_empty() else null)
	if enemies.is_empty():
		_end_fight(Outcome.WON)


## Phase two of [param enemy] (see [member EnemyData.phase_two_at]): its action loop changes, statuses may be
## cleansed, and its new intent is shown.
func enter_phase_two(enemy: Combatant) -> void:
	var removed: Array[StatusEffect] = enemy.enter_phase_two()
	var event := CombatEvent.make(CombatEvent.Type.PHASE_CHANGED)
	event.target = enemy
	event.text = enemy.enemy_data.phase_two_name
	record(event)
	for status: StatusEffect in removed:
		var expired := CombatEvent.make(CombatEvent.Type.STATUS_EXPIRED)
		expired.target = enemy
		expired.status = status
		record(expired)
	_record_intent(enemy)


## Adds mana to the pool during the player turn (GainManaEffect).
func gain_mana(amount: int) -> void:
	if not _is_player_turn() or amount <= 0:
		return
	mana += amount
	_record_mana()


## Puts [param count] copies of [param card] into the draw pile (shuffled in) or on the discard pile. The copies
## exist for this fight only: the run's deck is never touched.
func add_cards(card: CardData, count: int, into_draw_pile: bool, by: Combatant = null) -> void:
	var made: Array[CardData] = []
	for i: int in count:
		made.append(card)
		if into_draw_pile:
			draw_pile.insert(rng.randi_range(0, draw_pile.size()), card)
		else:
			discard_pile.append(card)
	var event := CombatEvent.make(CombatEvent.Type.CARDS_ADDED)
	event.source = by
	event.target = witch
	event.cards = made
	event.amount = count
	event.text = "draw" if into_draw_pile else "discard"
	record(event)


## Attaches [param spore] to [param count] random cards without one: draw pile cards first, then hand cards. Each
## spored card is a fight-local copy ([method CardData.with_spore]) put in the original's place.
func attach_spores(spore: CardData, count: int, by: Combatant = null) -> void:
	for i: int in count:
		var in_hand: bool = false
		var slots: Array[int] = _unspored_slots(draw_pile)
		if slots.is_empty():
			in_hand = true
			slots = _unspored_slots(hand)
		if slots.is_empty():
			return
		var slot: int = slots[rng.randi_range(0, slots.size() - 1)]
		var pile: Array[CardData] = hand if in_hand else draw_pile
		var spored: CardData = pile[slot].with_spore(spore)
		pile[slot] = spored
		var event := CombatEvent.make(CombatEvent.Type.SPORE_ATTACHED)
		event.source = by
		event.target = witch
		event.card = spored
		event.hand_index = slot if in_hand else -1
		record(event)


func _unspored_slots(pile: Array[CardData]) -> Array[int]:
	var slots: Array[int] = []
	for i: int in pile.size():
		if not pile[i].is_spored():
			slots.append(i)
	return slots


## A spored card was played: its spore's effects resolve once, from the witch.
func _trigger_spore(card: CardData) -> void:
	var event := CombatEvent.make(CombatEvent.Type.SPORE_TRIGGERED)
	event.source = witch
	event.card = card
	record(event)
	var ctx := EffectContext.new(self, witch, card.spore.effective_target_rule())
	for effect: CardEffect in card.spore.effects:
		if outcome != Outcome.ONGOING:
			return
		if effect != null:
			effect.apply(ctx)


## A card going to the discard pile loses its spore (the plain card goes there).
func _discard(card: CardData) -> void:
	discard_pile.append(card.without_spore())


## Resolves [param entry] again right now (an Echo): its ACTIVATION and every effect that happens on a replay.
## [param depth] guards chains of Echoes.
func resolve_again(entry: SequenceEntry, depth: int = 0) -> void:
	if entry == null or depth > sequence.entries.size() or outcome != Outcome.ONGOING:
		return
	var event := CombatEvent.make(CombatEvent.Type.ACTIVATION)
	event.source = entry.owner
	event.entry = entry
	event.entry_index = sequence.index_of(entry)
	event.replay = true
	record(event)
	var ctx := EffectContext.new(self, entry.owner, entry.default_rule(), entry, true)
	ctx.echo_depth = depth + 1
	entry.times_resolved += 1
	if not entry.is_enemy():
		_react_to_card_resolved()
	for effect: CardEffect in entry.effects():
		if outcome != Outcome.ONGOING:
			return
		if effect != null and effect.happens(true):
			effect.apply(ctx)


## Draws up to [param count] cards, reshuffling the discard pile into the draw pile mid-draw. Draws fewer
## when both piles are empty. When [param from_effect] is true the per-turn draw cap applies.
func draw_cards(count: int, from_effect: bool = false) -> void:
	var drawn: Array[CardData] = []
	for i: int in count:
		if from_effect and settings.max_effect_draws_per_turn > 0 and effect_draws_this_turn >= settings.max_effect_draws_per_turn:
			var capped := CombatEvent.make(CombatEvent.Type.DRAW_CAPPED)
			capped.text = "Draw limit reached this turn"
			record(capped)
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			if not drawn.is_empty():
				_record_cards_drawn(drawn)
				drawn = []
			draw_pile = discard_pile
			discard_pile = []
			_shuffle(draw_pile)
			record(CombatEvent.make(CombatEvent.Type.PILE_RESHUFFLED))
		var card: CardData = draw_pile.pop_back()
		hand.append(card)
		drawn.append(card)
		if from_effect:
			effect_draws_this_turn += 1
	_record_cards_drawn(drawn)
#endregion


#region Internals
func _is_player_turn() -> bool:
	return outcome == Outcome.ONGOING and phase == Phase.PLAYER_TURN


func _record_cards_drawn(drawn: Array[CardData]) -> void:
	if drawn.is_empty():
		return
	var event := CombatEvent.make(CombatEvent.Type.CARDS_DRAWN)
	event.target = witch
	event.amount = drawn.size()
	event.cards = drawn.duplicate()
	record(event)


## Moves the aim, recording AIM_CHANGED when it changed.
func _set_aim(target: Combatant) -> void:
	if target == aim:
		return
	aim = target
	var event := CombatEvent.make(CombatEvent.Type.AIM_CHANGED)
	event.source = witch
	event.target = target
	record(event)


func _record_mana() -> void:
	var event := CombatEvent.make(CombatEvent.Type.MANA_CHANGED)
	event.amount = mana
	record(event)


func _record_intent(enemy: Combatant) -> void:
	var event := CombatEvent.make(CombatEvent.Type.INTENT_CHANGED)
	event.target = enemy
	event.action = enemy.next_action()
	record(event)


func _shuffle(cards: Array[CardData]) -> void:
	for i: int in range(cards.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CardData = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


func _end_fight(result: Outcome) -> void:
	if outcome != Outcome.ONGOING:
		return
	outcome = result
	phase = Phase.OVER
	queue.clear()
	var event := CombatEvent.make(CombatEvent.Type.FIGHT_ENDED)
	event.text = "won" if result == Outcome.WON else "lost"
	record(event)


## Turn start order: PLAYER_TURN_STARTED, MANA_CHANGED (the pool refills to mana_per_turn), BLOCK_CLEARED,
## status ticks, CARDS_DRAWN, then the auto end check.
func _start_player_turn() -> void:
	phase = Phase.PLAYER_TURN
	turn += 1
	effect_draws_this_turn = 0
	var started := CombatEvent.make(CombatEvent.Type.PLAYER_TURN_STARTED)
	started.amount = turn
	record(started)
	mana = settings.mana_per_turn
	_record_mana()
	_clear_block(witch)
	if turn == 1 and witch_passives != null and witch_passives.start_block > 0:
		# After the turn's block reset, so the passive block covers the first enemy turn.
		EffectContext.new(self, witch, Targeting.Rule.SELF).gain_block(witch, witch_passives.start_block)
	_tick_statuses(witch)
	draw_cards(maxi(0, settings.hand_size - hand.size()))
	_auto_end_if_stuck(true)


## Gives the witch her [SequenceMightStatus] when [member witch_passives] has sequence damage (STATUS_APPLIED).
func _apply_sequence_might() -> void:
	if witch_passives == null or witch_passives.sequence_damage.is_empty():
		return
	var template: SequenceMightStatus = settings.sequence_might
	var might: SequenceMightStatus = template.duplicate() as SequenceMightStatus if template != null \
			else SequenceMightStatus.new()
	if template == null:
		might.id = &"sequence_might"
		might.display_name = "Sequence Might"
	might.permanent = true
	might.tiers = witch_passives.sequence_damage.duplicate()
	EffectContext.new(self, witch, Targeting.Rule.SELF).apply_status(witch, might)


## Ends the player turn by itself when [member CombatSettings.auto_end_turn] is on and no hand card can be
## played (see [method has_playable_card]). At the start of a turn this happens at most once in a row
## without a player action in between, so a deck that can never play cannot loop the fight on its own.
func _auto_end_if_stuck(at_turn_start: bool) -> void:
	if not settings.auto_end_turn or not _is_player_turn() or has_playable_card():
		return
	if at_turn_start:
		if idle_auto_ends > 0:
			return
		idle_auto_ends += 1
	var event := CombatEvent.make(CombatEvent.Type.TURN_AUTO_ENDED)
	event.text = "No cards left: the turn ends" if hand.is_empty() else "No playable cards: the turn ends"
	record(event)
	_end_turn()


func _clear_block(who: Combatant) -> void:
	if who.block <= 0:
		return
	var event := CombatEvent.make(CombatEvent.Type.BLOCK_CLEARED)
	event.target = who
	event.amount = who.block
	record(event)
	who.block = 0


## Counts every status down by one; statuses reaching 0 wear off. Statuses in [param fresh] (gained during the
## owner's own action this turn) are left alone, so they still cover its next turns.
func _tick_statuses(who: Combatant, fresh: Array[StatusEffect] = []) -> void:
	var kept: Array[StatusEffect] = []
	for status: StatusEffect in who.statuses:
		if status.permanent or fresh.has(status):
			kept.append(status)
			continue
		status.duration -= 1
		var event: CombatEvent
		if status.duration <= 0:
			event = CombatEvent.make(CombatEvent.Type.STATUS_EXPIRED)
		else:
			event = CombatEvent.make(CombatEvent.Type.STATUS_TICKED)
			kept.append(status)
		event.target = who
		event.status = status
		event.amount = maxi(0, status.duration)
		record(event)
	who.statuses = kept


func _add_entry(entry: SequenceEntry) -> void:
	var index: int = sequence.add(entry)
	var event := CombatEvent.make(CombatEvent.Type.ENTRY_ADDED)
	event.source = entry.owner
	event.entry = entry
	event.entry_index = index
	record(event)


## One enemy's turn: its block wears off, then it acts (or skips the turn while asleep: its intent stays), then
## its statuses count down. Enemy statuses tick AFTER acting, so a status of duration N covers its next N turns
## (Sleep 1 = one skipped turn, Charm 1 = one charmed action); the witch's tick at the start of her turn.
func _enemy_act(enemy: Combatant) -> void:
	_clear_block(enemy)
	var held: Array[StatusEffect] = enemy.statuses.duplicate()
	var mark: int = event_log.size()
	if enemy.is_asleep():
		var skipped := CombatEvent.make(CombatEvent.Type.TURN_SKIPPED)
		skipped.target = enemy
		skipped.text = "Asleep"
		record(skipped)
	else:
		var action: EnemyActionData = enemy.next_action()
		var phase_before: int = enemy.phase
		if action != null:
			# Enemy actions are not cards in the sequence: they resolve once, here, and are gone.
			queue.push_entry(SequenceEntry.of_action(action, enemy))
			_run_queue()
		if outcome != Outcome.ONGOING or not enemy.is_alive():
			return
		# Phase two started during its own action (a charmed enemy hitting itself) already reset the loop to its start.
		if enemy.phase == phase_before:
			enemy.advance_action()
	# A status it gave itself this turn (a self Rally, also one refreshed into a held copy) still covers its next turn.
	var fresh: Array[StatusEffect] = []
	for status: StatusEffect in enemy.statuses:
		if not held.has(status):
			fresh.append(status)
	for i: int in range(mark, event_log.size()):
		var event: CombatEvent = event_log[i]
		if event.type == CombatEvent.Type.STATUS_APPLIED and event.target == enemy and event.status != null \
				and not fresh.has(event.status):
			fresh.append(event.status)
	_tick_statuses(enemy, fresh)
	_record_intent(enemy)


## Every enemy with [member EnemyData.block_per_card_resolved] hardens when a player card resolves (replays too).
func _react_to_card_resolved() -> void:
	for enemy: Combatant in enemies:
		var amount: int = enemy.enemy_data.block_per_card_resolved if enemy.enemy_data != null else 0
		if amount > 0:
			var ctx := EffectContext.new(self, enemy, Targeting.Rule.SELF)
			ctx.gain_block(enemy, amount)


## Cards leaving the sequence (break or clear) go to the discard pile, in sequence order.
func _discard_entries(removed: Array[SequenceEntry]) -> void:
	for entry: SequenceEntry in removed:
		if entry.card != null and not entry.is_enemy():
			_discard(entry.card)


func _replay_all() -> void:
	for entry: SequenceEntry in sequence.entries:
		queue.push_entry(entry)
	_run_queue()


## Processes the queue one effect at a time. An entry whose enemy died is skipped; the fight ending clears the rest.
func _run_queue() -> void:
	var activated: SequenceEntry = null
	var ctx: EffectContext = null
	while not queue.is_empty() and outcome == Outcome.ONGOING:
		var item: ActionQueue.Item = queue.pop()
		var entry: SequenceEntry = item.entry
		if entry.is_enemy() and not entry.owner.is_alive():
			continue
		if entry != activated:
			activated = entry
			var event := CombatEvent.make(CombatEvent.Type.ACTIVATION)
			event.source = entry.owner
			event.entry = entry
			event.entry_index = sequence.index_of(entry)
			event.action = entry.action
			event.replay = entry.times_resolved > 0
			record(event)
			ctx = EffectContext.new(self, entry.owner, entry.default_rule(), entry, entry.times_resolved > 0)
			entry.times_resolved += 1
			if not entry.is_enemy():
				_react_to_card_resolved()
		if item.effect != null and item.effect.happens(ctx.replay):
			item.effect.apply(ctx)
	queue.clear()


## Deep copy for look-ahead (bots, previews). Resources are shared (read-only), runtime state is copied.
## With [param shuffle_draw_pile] the draw pile order is re-randomised so the copy cannot peek at the future.
func clone(shuffle_draw_pile: bool = false) -> CombatEngine:
	var copy := CombatEngine.new()
	copy.settings = settings
	copy.encounter = encounter
	copy.rng.seed = rng.seed
	copy.rng.state = rng.state
	var map: Dictionary[Combatant, Combatant] = {}
	copy.witch = witch.clone()
	map[witch] = copy.witch
	for enemy: Combatant in enemies:
		var e: Combatant = enemy.clone()
		map[enemy] = e
		copy.enemies.append(e)
	for enemy: Combatant in fallen:
		var f: Combatant = enemy.clone()
		map[enemy] = f
		copy.fallen.append(f)
	if aim != null:
		copy.aim = map.get(aim) as Combatant
	copy.sequence = SequenceTracker.new(sequence.allowed, sequence.cost_step)
	for entry: SequenceEntry in sequence.entries:
		var e2 := SequenceEntry.new()
		e2.card = entry.card
		e2.action = entry.action
		e2.cost = entry.cost
		e2.times_resolved = entry.times_resolved
		e2.owner = map[entry.owner]
		copy.sequence.entries.append(e2)
	copy.draw_pile = draw_pile.duplicate()
	copy.hand = hand.duplicate()
	copy.discard_pile = discard_pile.duplicate()
	copy.mana = mana
	copy.turn = turn
	copy.outcome = outcome
	copy.phase = phase
	copy.effect_draws_this_turn = effect_draws_this_turn
	copy.idle_auto_ends = idle_auto_ends
	copy.witch_passives = witch_passives
	if shuffle_draw_pile:
		copy.rng.randomize()
		copy._shuffle(copy.draw_pile)
	return copy
#endregion
