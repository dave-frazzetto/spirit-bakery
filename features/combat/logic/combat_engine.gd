class_name CombatEngine
extends RefCounted
## The combat rules (SDD 7, 11.1): node-free, instant, deterministic for a seed. Scenes drive it with
## [method play_card], [method sacrifice_card] and [method end_turn] and play back the recorded events.
## See features/combat/README.md for the full API.

enum Outcome { ONGOING, WON, LOST }
enum Phase { PLAYER_TURN, ENEMY_TURN, OVER }
enum PlayPreview { EXTEND, BREAK, UNAFFORDABLE }
## Deepest chain of on-death effects resolved (an on-death kill triggering another on-death...).
const MAX_DEATH_DEPTH: int = 8

var settings: CombatSettings
var rng := RandomNumberGenerator.new()
## Picks the second target of a Tempted enemy's action ([method pick_tempt_target]). Its own stream, apart from
## [member rng], so a Tempted enemy never changes the draws and shuffles; [method clone] copies it.
var tempt_rng := RandomNumberGenerator.new()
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
## by the engine: block at the first turn and Sequence Might in every hit on others ([method sequence_multiplier]).
## Null = none. Set it before [method start].
var witch_passives: WitchPassives = null
## Obi's Paw uses left this fight (not counting an armed one), from [member WitchPassives.paw_uses] at [method start].
var paw_charges: int = 0
## Obi's Paw is armed: the next card played costs 0 mana (see [method arm_paw]). Lost when the fight ends.
var paw_armed: bool = false
## Second Wind was spent this fight (the dungeon run remembers it for the rest of the run).
var second_wind_used: bool = false
## LOCKED Moonlight (the reserve meter, ADR moonlight-is-a-reserve-meter-...): what the spenders and Moon-phase links of
## the current sequence paid. The Moonlight itself is spent; what stays locked is its room in the meter: free
## ([method moonlight]) plus locked never passes [method moonlight_cap]. Each entry's share is
## [member SequenceEntry.locked]; an entry leaving the sequence frees it, a break frees the locked room, the end of the
## turn empties the whole meter. MOONLIGHT_LOCKED tells the view.
var moonlight_locked: int = 0
## The familiar's fight rules ([member CombatRequest.rules]); null = Obi's. Set before [method start].
var rules: FamiliarRules = null
## Fear (Oni's meter): kept between turns, 0 at the start of each fight.
var fear: int = 0
## Health sacrifices made this turn (the price rises with each).
var health_sacrifices: int = 0
## Health the witch lost since she last ended a turn and has not healed back: the grey part of her bar. Only tracked when
## [method heals_recent_loss_only].
var recent_loss: int = 0

var draw_pile: Array[CardData] = []
var hand: Array[CardData] = []
var discard_pile: Array[CardData] = []
## Ethereal cards that left the sequence (SDD 6 FR-16): out of this fight for good (the run's deck is never touched).
var exile_pile: Array[CardData] = []
var mana: int = 0
## Mana off the next card played (Moonrise, SDD 6 FR-19): set, never stacked; the next play uses it up (even a 0-cost or
## breaking one), a sacrifice does not, and it is lost at the end of the turn. Read costs through [method live_cost].
var cost_discount: int = 0
## Player turns started so far (1 during the first player turn).
var turn: int = 0
var outcome: Outcome = Outcome.ONGOING
var phase: Phase = Phase.PLAYER_TURN
## Enemy hits the witch's block or shield stopped (even partly) since her last turn ended (the HITS_STOPPED counter): the
## enemy turn, plus what an enemy defeated in her turn now still did to her (on-death effects).
var hits_stopped: int = 0
## Player turns in a row that ended by themselves at their start, with no play, sacrifice or End Turn since
## (loop guard: only one such turn is skipped per player action, so a hand that can never play cannot spin the fight).
var idle_auto_ends: int = 0
## How deep in a chain of on-death effects the engine is (transient recursion guard, never cloned).
var _death_depth: int = 0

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
	rules = request.rules


## Prepares state without starting (no events yet). Call [method start] next.
func setup(enc: EncounterData, deck: Array[CardData], health: int, max_health: int, rng_seed: int = -1, combat_settings: CombatSettings = null) -> void:
	settings = combat_settings if combat_settings != null else load_default_settings()
	if rng_seed >= 0:
		rng.seed = rng_seed
		tempt_rng.seed = hash([rng_seed, "tempt"])
	else:
		rng.randomize()
		tempt_rng.randomize()
	encounter = enc
	witch = Combatant.make_witch(health, max_health)
	sequence = SequenceTracker.from_settings(settings)
	if enc != null:
		# Copies of one EnemyData start one step apart in their action loops (front to back: 0, 1, 2, ...).
		for data: EnemyData in enc.enemies:
			var foe: Combatant = Combatant.make_enemy(data)
			foe.start_offset(_living_copies_of(data))
			enemies.append(foe)
	draw_pile = deck.duplicate()
	_shuffle(draw_pile)


static func load_default_settings() -> CombatSettings:
	var path := "res://data/combat/combat_settings.tres"
	if ResourceLoader.exists(path):
		return load(path) as CombatSettings
	return CombatSettings.new()


## Starts the fight: encounter start effects, intents, then the first player turn (where the passive start block is
## gained).
func start() -> void:
	record(CombatEvent.make(CombatEvent.Type.FIGHT_STARTED))
	paw_charges = witch_passives.paw_uses if witch_passives != null else 0
	paw_armed = false
	if enemies.is_empty():
		_end_fight(Outcome.WON)
		return
	_set_aim(enemies[0])
	if sacrifices_health():
		_record_sacrifice_price()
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
	var cost: int = live_cost(card)
	var used_paw: bool = paw_armed
	hand.remove_at(hand_index)
	mana -= cost
	var played := CombatEvent.make(CombatEvent.Type.CARD_PLAYED)
	played.source = witch
	played.card = card
	played.hand_index = hand_index
	played.amount = cost
	played.target = target if target != null else aimed_enemy()
	record(played)
	if target != null:
		_set_aim(target)
	_record_mana()
	if used_paw:
		# Obi's Paw paid for this card (its chain cost and links are untouched): a Moonrise discount waits for the next play.
		paw_armed = false
		_record_paw("spent")
	elif cost_discount > 0:
		# The discount is used up by this play, whatever it costs and whether it links (SDD 6 FR-19).
		set_cost_discount(0)
	if card.is_spored():
		_trigger_spore(card)
		if outcome != Outcome.ONGOING:
			return true
	var links: bool = sequence.would_extend(card)
	var broke_text: String = ""
	if links:
		# A card that links ONLY because the card before it is Moon-phase pays that card's Moonlight once, now, before
		# anything resolves: the link holds (later replays do not charge again) or, when short, fizzles and the card
		# starts a sequence of its own. A card that links by itself pays nothing.
		var phase_entry: SequenceEntry = _moon_phase_link_source(card)
		if phase_entry != null and not spend_moonlight(phase_entry.card.moon_phase_cost, phase_entry):
			var fizzled: CombatEvent = _witch_context(phase_entry).make_event(CombatEvent.Type.MOON_PHASE_FIZZLED, witch, phase_entry.card.moon_phase_cost)
			fizzled.text = "Not enough Moonlight: the link fizzles"
			record(fizzled)
			links = false
			broke_text = "Not enough Moonlight for %s: the sequence breaks" % phase_entry.display_name()
	if not links:
		var chain_cost: int = sequence.chain_cost_for(card)
		var removed: Array[SequenceEntry] = sequence.break_sequence()
		var broke := CombatEvent.make(CombatEvent.Type.SEQUENCE_BROKEN)
		broke.card = card
		broke.entries_removed = removed
		broke.text = broke_text if broke_text != "" else "%s (cost %d) does not link to the last card" % [card.display_name, chain_cost]
		record(broke)
		# A break frees the LOCKED room (its cards leave the sequence; that Moonlight was spent, nothing comes back) and
		# KEEPS the free Moonlight (ADR moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight): the breaking
		# card starts the new sequence with its own +1, and a breaking spender pays from the kept free Moonlight.
		_free_locked_moonlight()
		_discard_entries(removed)
	# The chain cost is fixed on entry, after a possible break (a dynamic cost card starts a new sequence at 0).
	var entry: SequenceEntry = SequenceEntry.of_card(card, witch, sequence.chain_cost_for(card))
	entry.mana_paid = cost
	entry.hand_others = hand.size()
	_add_entry(entry)
	_pay_spend_gate(entry)
	_replay_all()
	idle_auto_ends = 0
	_auto_end_if_stuck(false)
	return true


## A spender pays its spend gate ([SpendMoonlightEffect]) when it is PLAYED, before the replay (PRD new-moonlight-meter
## FR-4, ADR moonlight-spenders-pay-when-played): the meter shown at that moment decides. With enough FREE Moonlight the
## cost moves from free to locked ([method spend_moonlight]) and the entry is LIT for good; short, it is UNLIT for good
## and nothing is taken (locked Moonlight never counts). While the familiar is swallowed ([method familiar_swallowed]) it is
## always unlit. Every resolution, the
## first one included, reads the stored result. GATE_RESOLVED tells the view.
func _pay_spend_gate(entry: SequenceEntry) -> void:
	var cost: int = entry.card.spend_cost()
	if cost < 0:
		return
	var paid: bool = not familiar_swallowed() and entry.card.spend_gate().pay(self, entry)
	entry.gate_evaluated = true
	entry.gate_paid = paid
	var resolved: CombatEvent = _witch_context(entry).make_event(CombatEvent.Type.GATE_RESOLVED, witch, cost)
	resolved.text = "lit" if paid else "unlit"
	record(resolved)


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


## Gives up health for mana (Oni). The price rises with each use in a turn; it never takes the witch below 1 HP. It is
## not a hit: block, Shield and on-hit reactions play no part. Each use gives [member FamiliarRules.fear_per_sacrifice]
## Fear at once, so it can pay for the next card.
func sacrifice_health() -> bool:
	if not can_sacrifice_health():
		return false
	var price: int = health_price()
	witch.health -= price
	var event := CombatEvent.make(CombatEvent.Type.HEALTH_SACRIFICED)
	event.source = witch
	event.target = witch
	event.amount = price
	record(event)
	health_sacrifices += 1
	mana += rules.mana_per_sacrifice
	witch_lost(price)
	_record_sacrifice_price()
	_record_mana()
	_add_fear(rules.fear_per_sacrifice)
	idle_auto_ends = 0
	_auto_end_if_stuck(false)
	return true


## Ends the player turn: unused mana is lost (the pool refills to [member CombatSettings.mana_per_turn] next turn), the sequence clears, the whole hand is discarded (SDD 6 FR-6), end-of-turn status damage ticks on the witch (Poison; it can end the fight), her statuses expire (Moonlight too), every living enemy's block wears off, every living enemy acts front to back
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
	if cost_discount > 0:
		set_cost_discount(0)
	# The grey part is gone before Poison ticks and enemies act: what they take starts a new one.
	set_recent_loss(0)
	if not sequence.entries.is_empty():
		var cleared := CombatEvent.make(CombatEvent.Type.SEQUENCE_CLEARED)
		cleared.entries_removed = sequence.break_sequence()
		cleared.text = "Turn over: the sequence clears"
		record(cleared)
		_reset_moonlight_meter()
		_discard_entries(cleared.entries_removed)
	else:
		# The whole meter empties at the end of the turn, also with no sequence (a Blaze star's Moonlight).
		_reset_moonlight_meter()
	# The whole hand is discarded: a fresh hand_size is drawn next turn (SDD 6 FR-6).
	if not hand.is_empty():
		var discarded := CombatEvent.make(CombatEvent.Type.HAND_DISCARDED)
		discarded.target = witch
		discarded.cards = hand.duplicate()
		discarded.amount = hand.size()
		for card: CardData in hand:
			_discard(card)
		hand.clear()
		record(discarded)
	# End-of-turn status damage (Poison) ticks before her statuses expire; it can end the fight.
	_tick_end_of_turn(witch)
	if outcome != Outcome.ONGOING:
		return
	# Every status of the witch lasts until the end of her turn (SDD 6 FR-7).
	_expire_statuses(witch)
	phase = Phase.ENEMY_TURN
	hits_stopped = 0
	record(CombatEvent.make(CombatEvent.Type.ENEMY_TURN_STARTED))
	# Every enemy's block wears off once, before any of them acts: block one enemy gives another (the Tank's
	# Bulwark, ALLY_ALL) during this turn then lasts through the witch's next turn instead of being cleared when
	# the ally acts after the giver.
	for enemy: Combatant in enemies:
		if enemy.is_alive():
			_clear_block(enemy)
			_expire_statuses(enemy, true)
	# What each one showed when the turn began: an action lost since then is not swapped for one the player never saw.
	var shown: Dictionary[Combatant, EnemyActionData] = {}
	for enemy: Combatant in enemies:
		shown[enemy] = enemy.next_action()
	for enemy: Combatant in enemies.duplicate():
		if outcome != Outcome.ONGOING:
			break
		if enemy.is_alive():
			_enemy_act(enemy, shown[enemy])
	if outcome == Outcome.ONGOING:
		_start_player_turn()
#endregion


#region Queries
func is_over() -> bool:
	return outcome != Outcome.ONGOING


func can_play(hand_index: int) -> bool:
	return _is_player_turn() and hand_index >= 0 and hand_index < hand.size() and live_cost(hand[hand_index]) <= mana


## The mana [param card] costs right now (SDD 6 FR-19): its cost (a dynamic cost card: its chain cost now,
## [method SequenceTracker.chain_cost_for]) minus [member cost_discount], never below 0. Every affordability check
## (playable, auto end turn, preview, bots, card views) uses this. Obi's Paw armed makes every card cost 0 mana (the
## chain cost is a separate thing, see [method SequenceTracker.chain_cost_for]).
func live_cost(card: CardData) -> int:
	if paw_armed:
		return 0
	var base: int = sequence.chain_cost_for(card) if card.dynamic_cost else card.cost
	return maxi(0, base - cost_discount)


## The live numbers a card's text shows in hand (see [method CardEffect.live_text]): the witch's Moonlight pool (the spend
## gate lights its clause by it), her Frail
## ([code]block_factor[/code]), the living enemies, the other cards in the hand and the card's position in the sequence if it were played now (player entries + 1 when it links, else 1:
## a play that breaks restarts the sequence).
func live_info(card: CardData) -> Dictionary:
	var position: int = 1
	if sequence.has_player_entries() and would_extend(card):
		position = sequence.entries.filter(func(e: SequenceEntry) -> bool: return not e.is_enemy()).size() + 1
	var others: int = maxi(0, hand.size() - (1 if hand.has(card) else 0))
	var info: Dictionary = condition_facts(witch)
	info.merge({"spend_locked": familiar_swallowed(), "heals_recent_only": heals_recent_loss_only(), "living_enemies": enemies.size(), "position": position, "damage_notes": damage_notes(),
			"block_factor": DamageCalc.block_factor(witch), "hand_others": others, "hits_stopped": hits_stopped})
	return info


## The facts of the fight that effect conditions read ([method CardEffect.condition_met]), seen by [param who]. The card's own
## ones (its place in the sequence, what it spent, what it killed) are added by the caller.
func condition_facts(who: Combatant) -> Dictionary:
	var aimed: Combatant = aimed_enemy()
	var out: Dictionary = {"moonlight": moonlight(), "fear": fear, "block": who.block, "half_health": who.health * 2 <= who.max_health,
			"tempted": enemies.filter(func(e: Combatant) -> bool: return e.is_tempted()).size()}
	if aimed != null:
		out["intent"] = intended_attack(aimed)
	return out


## Whether a play may aim at [param target]: null (keep the aim) or a living enemy (a tempted one too).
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


## Whether this fight allows sacrificing CARDS at all: the witch's passives say so (a lit star unlocks it, ADR
## substance-lights-the-familiar-stars); a fight without passives (the combat test) is unrestricted.
func sacrifice_unlocked() -> bool:
	if sacrifices_health():
		return false
	return witch_passives == null or witch_passives.sacrifice_unlocked


#region Familiar rules
## Whether an enemy holds the familiar swallowed ([member EnemyData.phase_two_swallows_familiar], while its partner lives):
## no spend gate can pay, whatever the familiar's meter. The meter still fills, Moon-phase links still pay and every
## star still works.
func familiar_swallowed() -> bool:
	for enemy: Combatant in enemies:
		if enemy.partner != null and enemy.enemy_data.phase_two_swallows_familiar:
			return true
	return false


func uses_fear() -> bool:
	return rules != null and rules.meter == FamiliarRules.Meter.FEAR


func sacrifices_health() -> bool:
	return rules != null and rules.sacrifice == FamiliarRules.Sacrifice.HEALTH


func heals_recent_loss_only() -> bool:
	return rules != null and rules.heals_recent_loss_only


## The health the next sacrifice costs ([param ahead] more sacrifices from now); 0 when this fight has none.
func health_price(ahead: int = 0) -> int:
	if not sacrifices_health():
		return 0
	return rules.first_price + rules.price_step * (health_sacrifices + ahead)


## Whether health can buy mana now: it must leave the witch at 1 HP or more.
func can_sacrifice_health() -> bool:
	return sacrifices_health() and _is_player_turn() and witch.health - health_price() >= 1


## Whether buying mana with health would make some hand card affordable that is not now (the random bot never buys otherwise).
func health_sacrifice_useful() -> bool:
	if not can_sacrifice_health():
		return false
	var reach: int = mana + health_mana_available()
	return hand.any(func(c: CardData) -> bool: return live_cost(c) > mana and live_cost(c) <= reach)


## Whether a sacrifice could lead to a better turn: its mana buys a card ([method health_sacrifice_useful]), or its Fear
## could light the spend gate of a hand card she can still afford. Only the planner asks this: Fear alone never keeps a
## turn open ([method has_playable_card]).
func health_sacrifice_worth_trying() -> bool:
	if health_sacrifice_useful():
		return true
	if not uses_fear() or familiar_swallowed() or rules.fear_per_sacrifice <= 0 or not can_sacrifice_health():
		return false
	var reach: int = mana + health_mana_available()
	return hand.any(func(c: CardData) -> bool:
		return c.spend_gate() is SpendFearEffect and c.spend_gate().cost > fear and live_cost(c) <= reach)


## All the mana her health could still buy this turn, at the rising price.
func health_mana_available() -> int:
	if not sacrifices_health():
		return 0
	var health: int = witch.health
	var bought: int = 0
	while health - health_price(bought) >= 1:
		health -= health_price(bought)
		bought += 1
	return bought * rules.mana_per_sacrifice


## An enemy hit took health from the witch.
func gain_fear(entry: SequenceEntry = null) -> void:
	if uses_fear():
		_add_fear(rules.fear_per_hit, entry)


## Adds [param amount] Fear, up to the cap; nothing in a fight without Fear.
func _add_fear(amount: int, entry: SequenceEntry = null) -> void:
	if uses_fear():
		_set_fear(mini(fear + amount, rules.fear_cap), entry)


## A spender pays [param amount] Fear: false and nothing taken when she has less. Spent Fear is gone.
func spend_fear(amount: int, entry: SequenceEntry = null) -> bool:
	if not uses_fear() or fear < amount:
		return amount <= 0
	_set_fear(fear - amount, entry)
	return true


func _set_fear(value: int, entry: SequenceEntry = null) -> void:
	if value == fear:
		return
	fear = value
	record(_witch_context(entry).make_event(CombatEvent.Type.FEAR_CHANGED, witch, fear))


## The witch lost [param amount] health (any source): it joins the grey part.
func witch_lost(amount: int) -> void:
	if heals_recent_loss_only() and amount > 0:
		set_recent_loss(recent_loss + amount)


func set_recent_loss(value: int) -> void:
	value = clampi(value, 0, witch.max_health - witch.health)
	if value == recent_loss:
		return
	recent_loss = value
	record(_witch_context(null).make_event(CombatEvent.Type.RECENT_LOSS_CHANGED, witch, recent_loss))


func _record_sacrifice_price() -> void:
	var event := CombatEvent.make(CombatEvent.Type.SACRIFICE_PRICE_CHANGED)
	event.amount = health_price()
	record(event)
#endregion


## What playing [param card] would do right now.
func preview_play(card: CardData) -> PlayPreview:
	if live_cost(card) > mana:
		return PlayPreview.UNAFFORDABLE
	return PlayPreview.EXTEND if would_extend(card) else PlayPreview.BREAK


## The Moon-phase entry that [param card] would link after and so pay for: the last player entry, when it is Moon-phase
## and Moon-phase is the ONLY thing linking the card to it ([method SequenceTracker.links_only_by_moon_phase]); a card
## that links anyway (cost step, colour, Wildcard, Fits anywhere, R.E.M.) pays nothing. Null when nobody is paid.
func _moon_phase_link_source(card: CardData) -> SequenceEntry:
	var last: SequenceEntry = SequenceTracker.last_player_in(sequence.entries)
	if last != null and last.card != null and last.card.moon_phase and sequence.links_only_by_moon_phase(card):
		return last
	return null


## Whether [param card] would extend the sequence right now: it links ([method SequenceTracker.would_extend]) and, when
## Moon-phase is its only link, the witch has the Moonlight that card asks for (paid once, at play time). Previews, bots and
## views use this; [method play_card] follows the same rule.
func would_extend(card: CardData) -> bool:
	var phase_entry: SequenceEntry = _moon_phase_link_source(card)
	if phase_entry != null and moonlight() < phase_entry.card.moon_phase_cost:
		return false
	return sequence.would_extend(card)


## Whether [param card] would link only through Moon-phase but the witch is short of its cost (the play then breaks).
func moon_phase_short(card: CardData) -> bool:
	return sequence.would_extend(card) and not would_extend(card)


## The combinations linking [param card] to the last player entry (empty when it would break the sequence,
## or when there is no player entry yet).
func preview_combinations(card: CardData) -> Array[SequenceTracker.Combination]:
	if moon_phase_short(card):
		return []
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
	# Obi's Paw can still make any hand card free, so the turn does not end under the player's hands.
	if paw_charges > 0 and not hand.is_empty():
		return true
	var from_others: int = settings.sacrifice_mana * maxi(0, hand.size() - 1) if sacrifice_unlocked() else 0
	from_others += health_mana_available()
	for card: CardData in hand:
		if live_cost(card) <= mana + from_others:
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
	if can_sacrifice_health():
		out.append(CombatAction.make(CombatAction.Type.SACRIFICE_HEALTH))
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


## Damage the enemy's intent would deal to the witch right now through [method DamageCalc.hit] (its attack bonus and
## current statuses included, before block). Tempted, every hit is lowered by 50% (it also hits a second target).
## 0 while it is asleep (its next turn does not hit her).
func intent_damage(enemy: Combatant) -> int:
	return 0 if enemy.is_asleep() else _attack_on_witch(enemy, enemy.is_tempted())


## Damage the attack in [param enemy]'s next action would deal to the witch, whether or not it will reach her (asleep)
## and never halved by Tempt: the enemy's own full attack, what Puppy Eyes looks at and Pond Reflection turns back.
## 0 when it does not attack.
func intended_attack(enemy: Combatant) -> int:
	return _attack_on_witch(enemy, false)


func _attack_on_witch(enemy: Combatant, tempted: bool) -> int:
	var action: EnemyActionData = enemy.next_action()
	var total: int = 0
	if action == null:
		return total
	for effect: CardEffect in action.effects:
		var dmg: DamageEffect = effect as DamageEffect
		if dmg != null:
			total += _action_damage(enemy, dmg, witch, tempted)
	return total


## The second target of a Tempted [param source]'s action (ADR tempt-hits-the-witch-and-a-second-target-at-half): one
## of the other living enemies at random, from [member tempt_rng] (never [member rng]), or itself when it is alone.
## Null only when nobody is left.
func pick_tempt_target(source: Combatant) -> Combatant:
	var others: Array[Combatant] = enemies.filter(func(e: Combatant) -> bool: return e != source and e.is_alive())
	if others.is_empty():
		return source if source.is_alive() else null
	return others[tempt_rng.randi_range(0, others.size() - 1)]


#region Obi's stars
## Whether the Paw can be armed now: a player turn, a use left and not armed already.
func can_arm_paw() -> bool:
	return _is_player_turn() and not paw_armed and paw_charges > 0


## Arms Obi's Paw: the next card played costs 0 mana (its chain cost and links stay). Takes one use now, so the
## counter shows what is left; false when it cannot be armed.
func arm_paw() -> bool:
	if not can_arm_paw():
		return false
	paw_charges -= 1
	paw_armed = true
	_record_paw("armed")
	return true


## Takes the armed Paw back (the use returns). False when it is not armed or it is not the player turn.
func disarm_paw() -> bool:
	if not paw_armed or not _is_player_turn():
		return false
	paw_armed = false
	paw_charges += 1
	_record_paw("disarmed")
	return true


func _record_paw(text: String) -> void:
	var event := CombatEvent.make(CombatEvent.Type.PAW_CHANGED)
	event.source = witch
	event.amount = paw_charges
	event.text = text
	record(event)


## Extra damage percent the witch's stars add to a hit on [param target] right now: the low-health percent (while she is
## at or below its share of max HP; no star on the chart gives it today) plus Shellbreaker (the target has Block). Added together, then one factor in
## [method DamageCalc.hit].
func witch_damage_percent(target: Combatant) -> int:
	if witch_passives == null or witch == null:
		return 0
	var percent: int = 0
	if witch_passives.low_health_damage_percent > 0 and is_low_health():
		percent += witch_passives.low_health_damage_percent
	if witch_passives.block_breaker_percent > 0 and target != null and not target.is_witch and target.block > 0:
		percent += witch_passives.block_breaker_percent
	return percent


## Whether the witch is at or below the share of her max HP the low-health percent asks.
func is_low_health() -> bool:
	return witch_passives != null and witch.health * 100 <= witch.max_health * witch_passives.low_health_percent


## Lines the "Damage now" tooltip adds for the percent bonuses of her stars ([method CardData.get_live_formula]):
## the low-health percent while it applies, Shellbreaker whenever she has it (it depends on the target).
func damage_notes() -> Array[String]:
	var notes: Array[String] = []
	if witch_passives == null:
		return notes
	if witch_passives.low_health_damage_percent > 0 and is_low_health():
		notes.append("+%d%% Desperation (low HP)" % witch_passives.low_health_damage_percent)
	if witch_passives.block_breaker_percent > 0:
		notes.append("+%d%% Shellbreaker vs Block" % witch_passives.block_breaker_percent)
	return notes


## Second Wind: the lethal hit leaves the witch at the passive's percent of max HP (rounded up, at least 1), once per
## run. True when it saved her (she is alive again, SECOND_WIND recorded).
func _try_second_wind() -> bool:
	if witch_passives == null or witch_passives.second_wind_percent <= 0 or second_wind_used:
		return false
	second_wind_used = true
	witch.health = clampi(ceili(witch.max_health * witch_passives.second_wind_percent / 100.0 - 0.0001), 1, witch.max_health)
	var event := CombatEvent.make(CombatEvent.Type.SECOND_WIND)
	event.target = witch
	event.amount = witch.health
	record(event)
	return true
#endregion


## The witch's Sequence Might multiplier right now (lit familiar stars): the best tier reached by the player cards
## in the sequence, 1.0 without passives.
func sequence_multiplier() -> float:
	if witch_passives == null:
		return 1.0
	var cards: int = 0
	for e: SequenceEntry in sequence.entries:
		if not e.is_enemy():
			cards += 1
	return witch_passives.sequence_multiplier(cards)


## Damage one DamageEffect of [param enemy]'s next action would deal to the witch right now, before block: the
## same DamageCalc pipeline as EffectContext.deal_damage (base + counter bonus, flat bonuses, Frail, the witch's
## incoming hooks). The one intent damage formula, so Frail and damage-order changes show up automatically.
## Honours the effect's multiplier counter and extra hits (read now, as the action will at resolution), so the number is
## damage per hit x hits. An enemy action never pays a spend gate, so [member DamageEffect.paid_growth] adds nothing here.
## A Tempted enemy shows its damage on the witch, lowered by 50% (the hits on its second target are not shown).
func intent_hit_damage(enemy: Combatant, effect: DamageEffect) -> int:
	return _action_damage(enemy, effect, witch, enemy.is_tempted())


func _action_damage(enemy: Combatant, effect: DamageEffect, target: Combatant, tempted: bool = false) -> int:
	var ctx := EffectContext.new(self, enemy, Targeting.Rule.SELF)
	var per_hit: int = DamageCalc.hit(self, enemy, target, effect.base_for(ctx), effect.multiplier_for(ctx), tempted)
	return per_hit * effect.hits_for(ctx)


## Block one BlockEffect of [param enemy]'s next action (or [param action]) would give right now: amount plus its
## counter bonus, cut by the Frail of whoever gains it (the first target of the effect's rule; fallback the enemy).
## The same [method DamageCalc.block_gain] as [method EffectContext.gain_block]. 0 while it is Tempted (block does nothing).
func intent_block(enemy: Combatant, effect: BlockEffect, action: EnemyActionData = null) -> int:
	if enemy.is_tempted():
		return 0
	if action == null:
		action = enemy.next_action()
	var rule: Targeting.Rule = action.target_rule if action != null else Targeting.Rule.SELF
	var ctx := EffectContext.new(self, enemy, rule)
	var base: int = effect.amount + effect.bonus_amount * ctx.count(effect.bonus_per)
	var targets: Array[Combatant] = ctx.resolve_targets(effect.target)
	var gainer: Combatant = targets[0] if not targets.is_empty() else enemy
	return DamageCalc.block_gain(gainer, base)


## Poison stacks [param enemy]'s next action would put on its opponents (the witch): the stacks of every
## ApplyStatusEffect of a [PoisonStatus] whose rule lands on opponents. 0 while it is asleep (its next turn does not reach
## the witch), or without an action; Tempted, each one is halved, rounded up. Part of its threat (the bots, the forecast).
func intent_poison(enemy: Combatant) -> int:
	var action: EnemyActionData = enemy.next_action()
	if action == null or enemy.is_asleep():
		return 0
	return action_poison(action, enemy if enemy.is_tempted() else null)


## Poison stacks [param action] applies to its owner's opponents (see [method intent_poison]); a [param tempted_source]
## (the Tempted enemy, null otherwise) cuts each effect's stacks, rounded up ([method tempted_stacks]).
static func action_poison(action: EnemyActionData, tempted_source: Combatant = null) -> int:
	var total: int = 0
	for effect: CardEffect in action.effects:
		var fx: ApplyStatusEffect = effect as ApplyStatusEffect
		if fx == null or not (fx.status is PoisonStatus):
			continue
		if Targeting.hits_opponents(Targeting.effective(fx.target, action.target_rule)):
			total += tempted_stacks(fx.stacks, tempted_source) if tempted_source != null else fx.stacks
	return total


## A debuff of a Tempted [param source]'s action lands on each of its two targets at its
## [member TemptStatus.debuff_factor] (50% by default), rounded up.
static func tempted_stacks(stacks: int, source: Combatant) -> int:
	var tempt: TemptStatus = source.find_status_of(TemptStatus) as TemptStatus if source != null else null
	var factor: float = tempt.debuff_factor if tempt != null else 0.5
	return ceili(stacks * factor - 1e-6)


func all_combatants() -> Array[Combatant]:
	var out: Array[Combatant] = [witch]
	out.append_array(enemies)
	return out


## The source's opponents: the enemies for the witch, the witch for an enemy (a Tempted one too: its second target is
## added by the effects themselves, see [method pick_tempt_target]).
func opponents_of(source: Combatant) -> Array[Combatant]:
	if source.is_witch:
		return enemies
	var out: Array[Combatant] = []
	if witch.is_alive():
		out.append(witch)
	return out


## The source's allies (itself included).
func allies_of(source: Combatant) -> Array[Combatant]:
	if source.is_witch:
		return [witch]
	return enemies


## Debug: sets the witch's health (clamped 0..max) outside any play. 0 kills her through the normal loss path
## ([method handle_death]: the fight ends LOST and FIGHT_ENDED is recorded for the presentation). No-op once over.
func set_witch_health(value: int) -> void:
	if is_over():
		return
	witch.health = clampi(value, 0, witch.max_health)
	set_recent_loss(recent_loss)
	if not witch.is_alive():
		_end_fight(Outcome.LOST)


## Debug: every enemy falls now and the fight ends WON. On-death effects and second phases are skipped, so nothing
## splits, spawns or gets back up. No-op once over.
func win_now() -> void:
	if is_over():
		return
	var held: bool = familiar_swallowed()
	for foe: Combatant in enemies.duplicate():
		foe.health = 0
		enemies.erase(foe)
		fallen.append(foe)
		var died := CombatEvent.make(CombatEvent.Type.ENEMY_DIED)
		died.target = foe
		record(died)
	_record_familiar_freed(held)
	_set_aim(null)
	_end_fight(Outcome.WON)


func make_result() -> CombatResult:
	var result := CombatResult.new()
	result.won = outcome == Outcome.WON
	result.health = witch.health
	result.turns = turn
	result.second_wind_used = second_wind_used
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


## Removes a dead enemy, resolves its on-death effects ([member EnemyData.on_death_effects], SDD 6 FR-32) and ends
## the fight when no enemy is left after them (a last enemy that splits keeps the fight going). Every kill path comes
## here (a hit, each Sweep target, Eclipse's halving), so on-death effects trigger whatever killed it.
## A dead witch ends the fight as LOST at once (also when an on-death effect kills her).
## Phase-two partners: one that dies leaves its enemy's loop shorter ([method Combatant.lose_partner]); an enemy that dies
## takes its partner along (without the partner's on-death effects). Either way a swallowed familiar is free at once.
func handle_death(who: Combatant) -> void:
	if who.is_witch:
		if outcome == Outcome.ONGOING and _try_second_wind():
			return
		_end_fight(Outcome.LOST)
		return
	var index: int = enemies.find(who)
	var held: bool = familiar_swallowed()
	_fall(who)
	if who.partner != null:
		who.partner.health = 0
		_fall(who.partner)
		who.partner = null
	for owner: Combatant in enemies:
		if owner.partner == who:
			var intent: EnemyActionData = owner.next_action()
			owner.lose_partner()
			if owner.next_action() != intent:
				_record_intent(owner)
	_record_familiar_freed(held)
	if aim != null and not enemies.has(aim):
		_set_aim(enemies[0] if not enemies.is_empty() else null)
	_resolve_on_death(who, maxi(0, index))
	if aim == null and not enemies.is_empty():
		_set_aim(enemies[0])
	if outcome == Outcome.ONGOING and enemies.is_empty():
		_end_fight(Outcome.WON)


## [param who] leaves the living enemies (ENEMY_DIED).
func _fall(who: Combatant) -> void:
	enemies.erase(who)
	fallen.append(who)
	var died := CombatEvent.make(CombatEvent.Type.ENEMY_DIED)
	died.target = who
	record(died)


## Records FAMILIAR_FREED when the familiar was swallowed before ([param held]) and is not any more.
func _record_familiar_freed(held: bool) -> void:
	if held and not familiar_swallowed():
		record(CombatEvent.make(CombatEvent.Type.FAMILIAR_FREED))


## The number of living enemies built from [param data] (the stagger offset of the next copy).
func _living_copies_of(data: EnemyData) -> int:
	var n: int = 0
	for foe: Combatant in enemies:
		if foe.enemy_data == data and foe.is_alive():
			n += 1
	return n


## Spawns up to [param count] fresh enemies of [param data] (SpawnEnemiesEffect, splits; SDD 6 FR-32), front to back
## from [param at_index], never past [member CombatSettings.max_living_enemies] alive: the ones that do not fit fail
## (one EFFECT_FAILED). Each records ENEMY_SPAWNED then its INTENT_CHANGED; a spawn made during the enemy turn acts
## from the next enemy turn on (that turn iterates a copy of the list). Spawns never join [member encounter] (shared,
## never mutated), so they give no bones ([method RunState.bones_for_encounter] counts the encounter's enemies).
## Returns how many were spawned.
func spawn_enemies(data: EnemyData, count: int, at_index: int, by: Combatant) -> int:
	if data == null or count <= 0:
		return 0
	var room: int = maxi(0, settings.max_living_enemies - enemies.size())
	var made: int = mini(count, room)
	for k: int in made:
		var c: Combatant = Combatant.make_enemy(data)
		c.spawned = true
		c.start_offset(_living_copies_of(data))
		var at: int = clampi(at_index + k, 0, enemies.size())
		enemies.insert(at, c)
		var event := CombatEvent.make(CombatEvent.Type.ENEMY_SPAWNED)
		event.target = c
		event.source = by
		event.amount = at
		record(event)
		_record_intent(c)
	if made < count:
		var failed := CombatEvent.make(CombatEvent.Type.EFFECT_FAILED)
		failed.source = by
		failed.text = "No room for more enemies"
		record(failed)
	if aim == null and not enemies.is_empty():
		_set_aim(enemies[0])
	return made


## Resolves the on-death effects of [param who] (dead, removed from [member enemies] at [param index]) with it as
## source: ON_DEATH_TRIGGERED, then each effect's events. Spawns take its place. A chained death (an on-death effect
## that kills another enemy) recurses through [method handle_death], bounded by [member _death_depth].
func _resolve_on_death(who: Combatant, index: int) -> void:
	if who.enemy_data == null or who.enemy_data.on_death_effects.is_empty() or outcome != Outcome.ONGOING:
		return
	if _death_depth >= MAX_DEATH_DEPTH:
		return
	_death_depth += 1
	var triggered := CombatEvent.make(CombatEvent.Type.ON_DEATH_TRIGGERED)
	triggered.target = who
	triggered.source = who
	record(triggered)
	var ctx := EffectContext.new(self, who, Targeting.Rule.OPPONENT_FRONT)
	ctx.spawn_at = index
	for effect: CardEffect in who.enemy_data.on_death_effects:
		if outcome != Outcome.ONGOING:
			break
		if effect != null and ctx.runs(effect):
			effect.apply(ctx)
	_death_depth -= 1


## [param enemy] just reached its phase two threshold: it changes now, or, when its phase two waits
## ([member EnemyData.phase_two_waits]), it is stunned (STUNNED, no intent) until its next turn, which is only the change.
func reach_phase_two(enemy: Combatant) -> void:
	if not enemy.enemy_data.phase_two_waits:
		enter_phase_two(enemy)
		return
	enemy.stunned = true
	var event := CombatEvent.make(CombatEvent.Type.STUNNED)
	event.target = enemy
	record(event)
	_record_intent(enemy)


## Phase two of [param enemy] (see [member EnemyData.phase_two_at]): its action loop changes, statuses may be
## cleansed, its partner may appear (and the familiar be swallowed), and its new intent is shown.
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
	if enemy.enemy_data.phase_two_clears_bonuses:
		_clear_bonuses(enemy)
	_bring_partner(enemy)
	_record_intent(enemy)


## Takes away the Swell and the Shield charges of [param enemy] ([member EnemyData.phase_two_clears_bonuses]).
func _clear_bonuses(enemy: Combatant) -> void:
	if enemy.attack_bonus != 0:
		enemy.attack_bonus = 0
		var swell := CombatEvent.make(CombatEvent.Type.ATTACK_BONUS_CHANGED)
		swell.target = enemy
		record(swell)
	if enemy.shield_charges != 0:
		enemy.shield_charges = 0
		var shield := CombatEvent.make(CombatEvent.Type.SHIELD_CHANGED)
		shield.target = enemy
		record(shield)


## The enemy that appears with [param enemy]'s phase two ([member EnemyData.phase_two_partner]) takes the front place and the
## aim; the familiar is swallowed first when the data says so. With no room for it nothing of this happens.
func _bring_partner(enemy: Combatant) -> void:
	var data: EnemyData = enemy.enemy_data.phase_two_partner
	if data == null:
		return
	if enemy.enemy_data.phase_two_swallows_familiar and enemies.size() < settings.max_living_enemies:
		var swallowed := CombatEvent.make(CombatEvent.Type.FAMILIAR_SWALLOWED)
		swallowed.source = enemy
		record(swallowed)
	if spawn_enemies(data, 1, 0, enemy) > 0:
		enemy.partner = enemies[0]
		_set_aim(enemy.partner)


## Adds mana to the pool during the player turn (GainManaEffect).
func gain_mana(amount: int) -> void:
	if not _is_player_turn() or amount <= 0:
		return
	mana += amount
	_record_mana()


## The witch's Moonlight right now: the stacks of her [MoonlightStatus], 0 when she has none (SDD 6 FR-9).
func moonlight() -> int:
	var status: StatusEffect = witch.find_status_of(MoonlightStatus) if witch != null else null
	return status.stacks if status != null else 0


## The most Moonlight the reserve meter holds in this fight, free plus locked: the settings' cap plus the witch's star
## bonus ([member WitchPassives.moonlight_cap_bonus]). 0 = no cap, whatever the bonus. The meter view and the room read
## this, never the setting alone.
func moonlight_cap() -> int:
	if settings == null or settings.moonlight_cap <= 0:
		return 0
	return settings.moonlight_cap + (maxi(0, witch_passives.moonlight_cap_bonus) if witch_passives != null else 0)


## Room left in the reserve meter: the cap minus free and locked Moonlight (a large number when there is no cap).
func moonlight_room() -> int:
	var cap: int = moonlight_cap()
	if cap <= 0:
		return 1 << 30
	return maxi(0, cap - moonlight() - moonlight_locked)


## The witch gains [param amount] Moonlight through the normal status path (STATUS_APPLIED, amount = stacks after).
## Only what fits in the room left ([method moonlight_room]: the cap minus free and locked) is kept; the rest is lost
## (MOONLIGHT_WASTED, amount = lost). Nothing happens for 0 or less. [param entry] is the sequence entry gaining it.
func gain_moonlight(amount: int, entry: SequenceEntry = null) -> void:
	if amount <= 0 or witch == null or not witch.is_alive() or uses_fear():
		return
	var kept: int = mini(amount, moonlight_room())
	if kept < amount:
		record(_witch_context(entry).make_event(CombatEvent.Type.MOONLIGHT_WASTED, witch, amount - kept))
	if kept <= 0:
		return
	_witch_context(entry).apply_status(witch, settings.moonlight_template(), kept)


## The witch pays [param amount] Moonlight (a spender's gate or a Moon-phase link): false and no event when she has less
## FREE Moonlight. Otherwise the stacks drop (STATUS_CHANGED, amount = stacks now; at 0 the status goes, STATUS_EXPIRED)
## and the same amount is LOCKED ([member moonlight_locked], [member SequenceEntry.locked] of [param entry]):
## MOONLIGHT_LOCKED, amount = locked now. The Moonlight is spent; its room stays taken while the entry is in the sequence.
func spend_moonlight(amount: int, entry: SequenceEntry = null) -> bool:
	if amount <= 0:
		return true
	var status: StatusEffect = witch.find_status_of(MoonlightStatus)
	if status == null or status.stacks < amount:
		return false
	status.stacks -= amount
	var ctx: EffectContext = _witch_context(entry)
	var changed: CombatEvent = ctx.make_event(CombatEvent.Type.STATUS_CHANGED, witch, status.stacks)
	changed.status = status
	record(changed)
	if status.stacks <= 0:
		witch.statuses.erase(status)
		var expired: CombatEvent = ctx.make_event(CombatEvent.Type.STATUS_EXPIRED, witch, 0)
		expired.status = status
		record(expired)
	if entry != null:
		entry.locked += amount
	_set_moonlight_locked(moonlight_locked + amount, entry)
	return true


## A sequence break: every entry leaves the sequence, so nothing stays locked (MOONLIGHT_LOCKED 0); the free Moonlight
## stays. The entries keep their [member SequenceEntry.locked] share and [method _discard_entries] finds nothing more to
## free.
func _free_locked_moonlight() -> void:
	_set_moonlight_locked(0)


## The reserve meter empties (the end of the turn, the only time it does): free Moonlight goes (STATUS_EXPIRED) and
## nothing stays locked (MOONLIGHT_LOCKED 0). The entries keep their [member SequenceEntry.locked] share: they are
## leaving the sequence and [method _discard_entries] finds nothing more to free.
func _reset_moonlight_meter() -> void:
	if witch != null:
		var status: StatusEffect = witch.find_status_of(MoonlightStatus)
		if status != null:
			witch.statuses.erase(status)
			var expired: CombatEvent = _witch_context(null).make_event(CombatEvent.Type.STATUS_EXPIRED, witch, 0)
			expired.status = status
			record(expired)
	_set_moonlight_locked(0)


## Sets [member moonlight_locked] (never below 0) and records MOONLIGHT_LOCKED when it changed.
func _set_moonlight_locked(value: int, entry: SequenceEntry = null) -> void:
	value = maxi(0, value)
	if value == moonlight_locked:
		return
	moonlight_locked = value
	record(_witch_context(entry).make_event(CombatEvent.Type.MOONLIGHT_LOCKED, witch, moonlight_locked))


## Sets the discount on the next card played (Moonrise sets it, a play uses it up, the end of the turn drops it):
## replaces any discount there was (no stacking) and records DISCOUNT_CHANGED. [param entry] is the entry setting it.
func set_cost_discount(amount: int, entry: SequenceEntry = null) -> void:
	cost_discount = maxi(0, amount)
	record(_witch_context(entry).make_event(CombatEvent.Type.DISCOUNT_CHANGED, witch, cost_discount))


## A context for the witch's own events on behalf of [param entry] (its index and replay flag carried along).
func _witch_context(entry: SequenceEntry) -> EffectContext:
	return EffectContext.new(self, witch, Targeting.Rule.SELF, entry, entry != null and entry.times_resolved > 1)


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
	if _resolves_no_more(entry):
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
		if effect != null and ctx.runs(effect):
			effect.apply(ctx)
	_finish_resolution(entry)


## The Moonlight meter (PRD new-moonlight-meter FR-1, FR-2): a player entry that just resolved (its first play, a
## replay or an echo) adds [member CombatSettings.moonlight_per_resolution] after all its effects, up to the cap.
## Enemy entries add nothing, and nothing is added once the fight is over.
func _finish_resolution(entry: SequenceEntry) -> void:
	if entry == null or entry.is_enemy() or outcome != Outcome.ONGOING:
		return
	gain_moonlight(settings.moonlight_per_resolution, entry)


## Draws up to [param count] cards, reshuffling the discard pile into the draw pile mid-draw. Draws fewer
## when both piles are empty (no per-turn draw limit: SDD 6 FR-6).
func draw_cards(count: int) -> void:
	var drawn: Array[CardData] = []
	for i: int in count:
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
## CARDS_DRAWN (a fresh hand: the last one was discarded at the end of the turn), then the auto end check.
func _start_player_turn() -> void:
	phase = Phase.PLAYER_TURN
	turn += 1
	var started := CombatEvent.make(CombatEvent.Type.PLAYER_TURN_STARTED)
	started.amount = turn
	record(started)
	mana = settings.mana_per_turn
	_record_mana()
	if health_sacrifices > 0:
		health_sacrifices = 0
		_record_sacrifice_price()
	_clear_block(witch)
	_expire_statuses(witch, true)
	if witch_passives != null and witch_passives.turn_moonlight > 0:
		gain_moonlight(witch_passives.turn_moonlight)
	if turn == 1 and witch_passives != null and witch_passives.start_block > 0:
		# After the turn's block reset, so the passive block covers the first enemy turn.
		EffectContext.new(self, witch, Targeting.Rule.SELF).gain_block(witch, witch_passives.start_block)
	draw_cards(maxi(0, settings.hand_size - hand.size()))
	_auto_end_if_stuck(true)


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


## End-of-turn status damage of [param who] (Poison, SDD 6 FR-32): each status's
## [method StatusEffect.end_of_turn_damage] is lost as health, ignoring block. It is not a hit: no Frail, Moonlight,
## attack bonus or shields (FR-20 keeps damage over time out of Frail). One DAMAGE event per status (source = target =
## [param who], status = the status). Only the witch ticks for now (the SDD puts Poison on the witch only); called
## before [method _expire_statuses], so Poison applied on an enemy turn ticks once at the end of her next turn.
func _tick_end_of_turn(who: Combatant) -> void:
	for status: StatusEffect in who.statuses.duplicate():
		if not who.is_alive() or outcome != Outcome.ONGOING:
			return
		var amount: int = status.end_of_turn_damage()
		if amount <= 0:
			continue
		var lost: int = clampi(amount, 0, who.health)
		who.health -= lost
		var event := CombatEvent.make(CombatEvent.Type.DAMAGE)
		event.source = who
		event.target = who
		event.amount = lost
		event.status = status
		event.text = status.display_name
		record(event)
		if who.is_witch:
			witch_lost(lost)
		if not who.is_alive():
			handle_death(who)
			if outcome != Outcome.ONGOING or not who.is_alive():
				return
		elif who.should_enter_phase_two():
			reach_phase_two(who)


## The end of [param who]'s turn: every status expires (one STATUS_EXPIRED each; SDD 6 FR-7). With [param at_turn_start]
## the ones that last until its next turn go instead (Recoil).
func _expire_statuses(who: Combatant, at_turn_start: bool = false) -> void:
	for status: StatusEffect in who.expire_statuses(at_turn_start):
		var event := CombatEvent.make(CombatEvent.Type.STATUS_EXPIRED)
		event.target = who
		event.status = status
		record(event)


func _add_entry(entry: SequenceEntry) -> void:
	var index: int = sequence.add(entry)
	var event := CombatEvent.make(CombatEvent.Type.ENTRY_ADDED)
	event.source = entry.owner
	event.entry = entry
	event.entry_index = index
	record(event)


## One enemy's turn (its block already wore off at the start of the enemy turn, see [method _end_turn]): it acts (or skips the turn while asleep: its intent stays), then
## its turn ends and every status it has expires (SDD 6 FR-7): a status the witch gave it covers exactly this turn
## (Sleep = one skipped turn, Tempted = one tempted action); one it gained during this turn ends with it.
## A stunned enemy (also one its own Haunt stuns right here) only changes into its phase two. [param shown] is the action it
## showed when the enemy turn began: when that one left the loop since (its partner died), it does nothing this turn.
func _enemy_act(enemy: Combatant, shown: EnemyActionData = null) -> void:
	# Read before Haunt ticks: a tick that starts phase two must not swap in an action the player never saw.
	var action: EnemyActionData = enemy.next_action()
	var phase_before: int = enemy.phase
	_tick_haunt(enemy)
	if outcome != Outcome.ONGOING or not enemy.is_alive():
		return
	if enemy.stunned:
		enter_phase_two(enemy)
		_expire_statuses(enemy)
		return
	if shown != null and shown.only_with_partner and enemy.partner == null:
		var idle := CombatEvent.make(CombatEvent.Type.TURN_SKIPPED)
		idle.target = enemy
		idle.text = "Nothing to do"
		record(idle)
	elif enemy.is_asleep():
		var skipped := CombatEvent.make(CombatEvent.Type.TURN_SKIPPED)
		skipped.target = enemy
		skipped.text = "Asleep"
		record(skipped)
	else:
		if action != null:
			# Enemy actions are not cards in the sequence: they resolve once, here, and are gone.
			queue.push_entry(SequenceEntry.of_action(action, enemy))
			_run_queue()
		if outcome != Outcome.ONGOING or not enemy.is_alive():
			return
		# Phase two started this turn (Haunt, or Recoil during its action) already reset the loop to its start.
		if enemy.phase == phase_before:
			enemy.advance_action()
	_expire_statuses(enemy)
	_record_intent(enemy)


## Haunt at the start of [param enemy]'s turn, asleep or not: it loses health equal to the stack (not a hit), then the
## stack halves. A death or phase-two cleanse on the way ends the tick there: a removed Haunt is never put back.
func _tick_haunt(enemy: Combatant) -> void:
	var haunt: StatusEffect = enemy.find_status_of(HauntStatus)
	if haunt == null:
		return
	EffectContext.new(self, enemy, Targeting.Rule.SELF).lose_health(enemy, haunt.stacks, haunt)
	if outcome != Outcome.ONGOING or not enemy.is_alive() or not enemy.statuses.has(haunt):
		return
	haunt.stacks = haunt.stacks >> 1
	var type: CombatEvent.Type = CombatEvent.Type.STATUS_CHANGED
	if haunt.stacks <= 0:
		enemy.statuses.erase(haunt)
		type = CombatEvent.Type.STATUS_EXPIRED
	var event := CombatEvent.make(type)
	event.target = enemy
	event.status = haunt
	event.amount = haunt.stacks
	record(event)


## Every enemy with [member EnemyData.block_per_card_resolved] hardens when a player card resolves (replays too).
func _react_to_card_resolved() -> void:
	for enemy: Combatant in enemies:
		var amount: int = enemy.enemy_data.block_per_card_resolved if enemy.enemy_data != null else 0
		if amount > 0:
			var ctx := EffectContext.new(self, enemy, Targeting.Rule.SELF)
			ctx.gain_block(enemy, amount)


## Cards leaving the sequence (break or clear) go to the discard pile, in sequence order; Ethereal cards are exiled
## instead (SDD 6 FR-16: CARDS_EXILED, after the break or clear event). A card leaving frees the room its payment held
## in the reserve meter (its Moonlight is not given back); after a break or a clear nothing is locked any more.
func _discard_entries(removed: Array[SequenceEntry]) -> void:
	var exiled: Array[CardData] = []
	var freed: int = 0
	for entry: SequenceEntry in removed:
		freed += entry.locked
	if freed > 0 and moonlight_locked > 0:
		_set_moonlight_locked(moonlight_locked - freed)
	for entry: SequenceEntry in removed:
		if entry.card == null or entry.is_enemy():
			continue
		if entry.card.ethereal:
			var plain: CardData = entry.card.without_spore()
			exile_pile.append(plain)
			exiled.append(plain)
		else:
			_discard(entry.card)
	if not exiled.is_empty():
		var event := CombatEvent.make(CombatEvent.Type.CARDS_EXILED)
		event.target = witch
		event.cards = exiled
		event.amount = exiled.size()
		record(event)


## Replays the whole sequence.
func _replay_all() -> void:
	for entry: SequenceEntry in sequence.entries:
		queue.push_entry(entry)
	_run_queue()


## An Ethereal entry resolves once (SDD 6 FR-16): never on replays, never again.
func _resolves_no_more(entry: SequenceEntry) -> bool:
	return entry.card != null and entry.card.ethereal and entry.times_resolved > 0


## Processes the queue one effect at a time. An entry whose enemy died is skipped; the fight ending clears the rest.
## An Ethereal entry that already resolved is skipped whole (no activation).
func _run_queue() -> void:
	var activated: SequenceEntry = null
	var skipped: SequenceEntry = null
	var ctx: EffectContext = null
	while not queue.is_empty() and outcome == Outcome.ONGOING:
		var item: ActionQueue.Item = queue.pop()
		var entry: SequenceEntry = item.entry
		if entry.is_enemy() and not entry.owner.is_alive():
			continue
		if entry == skipped:
			continue
		if entry != activated:
			_finish_resolution(activated)
			activated = null
			skipped = null
			if outcome != Outcome.ONGOING:
				break
			if _resolves_no_more(entry):
				skipped = entry
				continue
			activated = entry
			var event := CombatEvent.make(CombatEvent.Type.ACTIVATION)
			event.source = entry.owner
			event.entry = entry
			event.entry_index = sequence.index_of(entry)
			event.action = entry.action
			event.replay = entry.times_resolved > 0
			record(event)
			ctx = EffectContext.new(self, entry.owner, entry.default_rule(), entry, entry.times_resolved > 0)
			# A Tempted enemy's action hits the witch and a second target, every hit and debuff at half (ADR
			# tempt-hits-the-witch-and-a-second-target-at-half). Its on-death effects are not its action.
			ctx.tempted = entry.is_enemy() and entry.owner.is_tempted()
			entry.times_resolved += 1
			if not entry.is_enemy():
				_react_to_card_resolved()
		if item.effect != null and ctx.runs(item.effect):
			item.effect.apply(ctx)
	_finish_resolution(activated)
	queue.clear()


## Deep copy for look-ahead (bots, previews). Resources are shared (read-only), runtime state is copied.
## With [param shuffle_draw_pile] the draw pile order is re-randomised so the copy cannot peek at the future.
func clone(shuffle_draw_pile: bool = false) -> CombatEngine:
	var copy := CombatEngine.new()
	copy.settings = settings
	copy.encounter = encounter
	copy.rng.seed = rng.seed
	copy.rng.state = rng.state
	copy.tempt_rng.seed = tempt_rng.seed
	copy.tempt_rng.state = tempt_rng.state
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
	for enemy: Combatant in enemies:
		if enemy.partner != null:
			map[enemy].partner = map[enemy.partner]
	if aim != null:
		copy.aim = map.get(aim) as Combatant
	copy.sequence = SequenceTracker.new(sequence.allowed, sequence.cost_step)
	for entry: SequenceEntry in sequence.entries:
		var e2 := SequenceEntry.new()
		e2.card = entry.card
		e2.action = entry.action
		e2.cost = entry.cost
		e2.mana_paid = entry.mana_paid
		e2.times_resolved = entry.times_resolved
		e2.gate_evaluated = entry.gate_evaluated
		e2.gate_paid = entry.gate_paid
		e2.locked = entry.locked
		e2.hand_others = entry.hand_others
		e2.owner = map[entry.owner]
		copy.sequence.entries.append(e2)
	copy.draw_pile = draw_pile.duplicate()
	copy.hand = hand.duplicate()
	copy.discard_pile = discard_pile.duplicate()
	copy.exile_pile = exile_pile.duplicate()
	copy.mana = mana
	copy.cost_discount = cost_discount
	copy.turn = turn
	copy.hits_stopped = hits_stopped
	copy.outcome = outcome
	copy.phase = phase
	copy.idle_auto_ends = idle_auto_ends
	copy.witch_passives = witch_passives
	copy.paw_charges = paw_charges
	copy.paw_armed = paw_armed
	copy.second_wind_used = second_wind_used
	copy.moonlight_locked = moonlight_locked
	copy.rules = rules
	copy.fear = fear
	copy.health_sacrifices = health_sacrifices
	copy.recent_loss = recent_loss
	if shuffle_draw_pile:
		copy.rng.randomize()
		copy._shuffle(copy.draw_pile)
	return copy
#endregion
