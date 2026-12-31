class_name PlayOutcomePreview
extends RefCounted
## What playing one hand card would do right now (the drag-over preview, SDD 3 "static mana pool"): the play
## and the replay of the whole sequence, resolved on a clone of the fight. Built by
## [method CombatEngine.preview_play_outcome]; the real engine is never touched. Stops at the end of the play:
## no auto end turn and no enemy turn are included.


## The effect of the play on one enemy that is alive now.
class EnemyOutcome:
	extends RefCounted
	## The REAL engine's combatant (safe to look up in the view).
	var enemy: Combatant
	## Health the enemy would lose (sum of DAMAGE events, after block).
	var health_lost: int = 0
	## Block the enemy would lose to damage.
	var block_lost: int = 0
	## Block the enemy would gain (enemy-targeted block effects are rare but possible).
	var block_gained: int = 0
	## Health and block the enemy would end the play with (health 0 when it dies).
	var health_after: int = 0
	var block_after: int = 0
	## True when the enemy would die during the play.
	var dies: bool = false
	## Dream state at the end of the play: asleep (skips its next turn), Tempted (also hits another enemy), and whether a
	## hit would wake it during the play (Rude Awakening hits, total bonus damage in [member wake_bonus]).
	var asleep_after: bool = false
	var tempted_after: bool = false
	var woken: int = 0
	var wake_bonus: int = 0
	## Shield charges the play would spend on this enemy (one per hit while it has any) and the charges it would
	## end the play with (SDD 6 FR-32).
	var shields_spent: int = 0
	var shields_after: int = 0

	## Health plus block lost (what a "damage dealt" badge shows).
	func total_damage() -> int:
		return health_lost + block_lost


## The card that would be played and its current hand position.
var card: CardData
var hand_index: int = -1
## The REAL engine's enemy the play aims at (the aim the play would leave; null when none is alive).
var target: Combatant
## True when the card would extend the sequence, false when it would break it and start a new one.
var extends_sequence: bool = false
## One entry per enemy alive now, front to back (same order as [member CombatEngine.enemies]).
var enemies: Array[EnemyOutcome] = []
## Block the witch would gain (sum of BLOCK_GAINED events on her).
var witch_block_gained: int = 0
## Health the witch would actually restore (sum of HEAL events on her).
var witch_healed: int = 0
## Health the witch would lose to her own effects (self-damage), and block lost to it.
var witch_health_lost: int = 0
var witch_block_lost: int = 0
## Mana the witch would gain from effects.
var mana_gained: int = 0
## Health and block the witch would end the play with.
var witch_health_after: int = 0
var witch_block_after: int = 0
## Enemies the play would spawn (on-death splits, SDD 6 FR-32). They are not in [member enemies] (they are not alive
## now), and a last enemy that splits does not win the fight.
var spawned: int = 0
## The Moonlight meter right after the play and its replay (PRD new-moonlight-meter FR-23): read off the play's own
## events, so nothing that would come after the play (an automatic end of the turn emptying the meter) counts.
var moonlight_after: int = 0
## The reserve meter (ADR moonlight-is-a-reserve-meter-...): free and locked Moonlight before the play, locked right after it.
var moonlight_before: int = 0
var locked_before: int = 0
var locked_after: int = 0
## Moonlight the play would LOCK (the held spender's gate and / or the Moon-phase link it pays), 0 when it pays nothing.
var moonlight_locked_by_play: int = 0
## Moonlight the held card asks and could not pay (its spend gate stays unlit; a Moon-phase link that fizzles), 0 when
## it asks nothing or pays.
var moonlight_needed: int = 0
## True when the play would break the sequence: the locked room frees (its cards leave the sequence) before the card
## enters; the free Moonlight stays (ADR moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight).
var breaks_sequence: bool = false
## Locked Moonlight the break would free ([member locked_before] when [member breaks_sequence], else 0).
var locked_freed: int = 0
## Oni's Fear before the play and right after it.
var fear_before: int = 0
var fear_after: int = 0
## The played card's spend gate: [constant SequenceEntry.GATE_NONE] (no gate), [constant SequenceEntry.GATE_LIT]
## (it would pay) or [constant SequenceEntry.GATE_UNLIT].
var gate_state: int = -1
## True when the play would win the fight (every enemy dies) or lose it (the witch dies).
var fight_won: bool = false
var fight_lost: bool = false


## Plays the hand card [param hand_index] on [param sim] (a clone of [param real] with auto end turn off) and
## reads the outcome off the clone's event log. Null when the clone refuses the play.
## [param target] (a REAL engine enemy, or null to keep the aim) aims the play.
static func build(real: CombatEngine, sim: CombatEngine, hand_index: int, target: Combatant = null) -> PlayOutcomePreview:
	var preview := PlayOutcomePreview.new()
	preview.card = real.hand[hand_index]
	preview.hand_index = hand_index
	preview.target = target if target != null else real.aimed_enemy()
	preview.extends_sequence = real.would_extend(preview.card)
	# Clone order matches: sim.enemies[i] is real.enemies[i] (the copy is made before anything dies or spawns; sim
	# enemies spawned during the play are simply not in by_sim).
	var by_sim: Dictionary[Combatant, EnemyOutcome] = {}
	for i: int in real.enemies.size():
		var outcome := EnemyOutcome.new()
		outcome.enemy = real.enemies[i]
		preview.enemies.append(outcome)
		by_sim[sim.enemies[i]] = outcome
	var start: int = sim.event_log.size()
	preview.fear_before = sim.fear
	preview.moonlight_after = sim.moonlight()
	preview.moonlight_before = sim.moonlight()
	preview.locked_before = sim.moonlight_locked
	preview.locked_after = sim.moonlight_locked
	preview.breaks_sequence = real.sequence.has_player_entries() and not preview.extends_sequence
	preview.locked_freed = preview.locked_before if preview.breaks_sequence else 0
	if real.moon_phase_short(preview.card):
		var phase: SequenceEntry = SequenceTracker.last_player_in(real.sequence.entries)
		preview.moonlight_needed = phase.card.moon_phase_cost
	var breaking: bool = preview.breaks_sequence
	var meter_open: bool = true
	var played_entry: SequenceEntry = null
	var mana_before: int = sim.mana - sim.live_cost(sim.hand[hand_index])
	var sim_target: Combatant = sim.enemies[real.enemies.find(target)] if target != null and real.enemies.has(target) else null
	if not sim.play_card(hand_index, sim_target):
		return null
	preview.mana_gained = maxi(0, sim.mana - mana_before)
	for event: CombatEvent in sim.event_log.slice(start):
		var on_witch: bool = event.target == sim.witch
		var foe: EnemyOutcome = by_sim.get(event.target) as EnemyOutcome
		if event.type in [CombatEvent.Type.SEQUENCE_CLEARED, CombatEvent.Type.TURN_AUTO_ENDED, CombatEvent.Type.ENEMY_TURN_STARTED]:
			meter_open = false
		if meter_open and on_witch and event.status is MoonlightStatus:
			match event.type:
				CombatEvent.Type.STATUS_APPLIED, CombatEvent.Type.STATUS_CHANGED:
					preview.moonlight_after = event.amount
				CombatEvent.Type.STATUS_EXPIRED:
					preview.moonlight_after = 0
		if meter_open and event.type == CombatEvent.Type.MOONLIGHT_LOCKED:
			if event.amount > preview.locked_after and not breaking:
				preview.moonlight_locked_by_play += event.amount - preview.locked_after
			preview.locked_after = event.amount
		match event.type:
			CombatEvent.Type.ENTRY_ADDED:
				if played_entry == null and event.entry != null and event.entry.card == preview.card:
					played_entry = event.entry
					breaking = false
			CombatEvent.Type.GATE_RESOLVED:
				if event.entry != null and event.entry == played_entry:
					preview.gate_state = SequenceEntry.GATE_LIT if event.text == "lit" else SequenceEntry.GATE_UNLIT
					if preview.gate_state == SequenceEntry.GATE_UNLIT and preview.moonlight_needed == 0 \
							and not real.familiar_swallowed():
						preview.moonlight_needed = event.amount
			CombatEvent.Type.DAMAGE:
				if on_witch:
					preview.witch_health_lost += event.amount
					preview.witch_block_lost += event.blocked
				elif foe != null:
					foe.health_lost += event.amount
					foe.block_lost += event.blocked
			CombatEvent.Type.BLOCK_GAINED:
				if on_witch:
					preview.witch_block_gained += event.amount
				elif foe != null:
					foe.block_gained += event.amount
			CombatEvent.Type.HEAL:
				if on_witch:
					preview.witch_healed += event.amount
			CombatEvent.Type.WOKEN:
				if foe != null:
					foe.woken += 1
					foe.wake_bonus += event.amount
			CombatEvent.Type.ENEMY_DIED:
				if foe != null:
					foe.dies = true
			CombatEvent.Type.SHIELD_CHANGED:
				if foe != null and event.text == "spent":
					foe.shields_spent += 1
			CombatEvent.Type.ENEMY_SPAWNED:
				preview.spawned += 1
	for sim_enemy: Combatant in by_sim:
		var outcome: EnemyOutcome = by_sim[sim_enemy]
		outcome.health_after = maxi(0, sim_enemy.health)
		outcome.block_after = sim_enemy.block
		outcome.shields_after = sim_enemy.shield_charges
		outcome.asleep_after = sim_enemy.is_alive() and sim_enemy.is_asleep()
		outcome.tempted_after = sim_enemy.is_alive() and sim_enemy.is_tempted()
	preview.fear_after = sim.fear
	preview.witch_health_after = maxi(0, sim.witch.health)
	preview.witch_block_after = sim.witch.block
	preview.fight_won = sim.outcome == CombatEngine.Outcome.WON
	preview.fight_lost = sim.outcome == CombatEngine.Outcome.LOST
	return preview


## The outcome for [param enemy] (a combatant of the real engine), or null when it was not alive.
func outcome_for(enemy: Combatant) -> EnemyOutcome:
	for outcome: EnemyOutcome in enemies:
		if outcome.enemy == enemy:
			return outcome
	return null


## Number of enemies that would die.
func kills() -> int:
	var n: int = 0
	for outcome: EnemyOutcome in enemies:
		if outcome.dies:
			n += 1
	return n
