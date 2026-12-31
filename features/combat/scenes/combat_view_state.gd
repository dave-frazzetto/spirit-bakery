class_name CombatViewState
extends RefCounted
## What the combat scene currently SHOWS, built by applying the engine's [CombatEvent]s one at a time.
## The engine resolves a whole play instantly, so reading its live state while animating would reveal the
## end result early; this mirror advances only as the playback reaches each event. Node-free, so a test
## can prove that after replaying every event it equals the engine state.

class Shown:
	extends RefCounted
	var health: int = 0
	var max_health: int = 1
	var block: int = 0
	var alive: bool = true
	## One dictionary per status: id, name, stacks, shows_stacks, color, description.
	var statuses: Array[Dictionary] = []
	## Permanent attack bonus trait (Swell).
	var attack_bonus: int = 0
	## Waiting for its phase two: no intent, the stun symbol instead.
	var stunned: bool = false
	## Shield charges left (SDD 6 FR-32).
	var shield_charges: int = 0

	func find_status(id: StringName) -> int:
		for i: int in statuses.size():
			if statuses[i]["id"] == id:
				return i
		return -1


var shown: Dictionary[Combatant, Shown] = {}
var witch: Combatant
## Living enemies, front to back.
var enemies: Array[Combatant] = []
var hand: Array[CardData] = []
var draw_count: int = 0
var discard_count: int = 0
## Ethereal cards exiled so far (SDD 6 FR-16).
var exile_count: int = 0
var mana: int = 0
## Locked Moonlight of the reserve meter (mirrors [member CombatEngine.moonlight_locked] through MOONLIGHT_LOCKED).
var moonlight_locked: int = 0
## Oni's rules: Fear, the next health price and the healable (grey) part of the witch's bar.
var fear: int = 0
var sacrifice_price: int = 0
var recent_loss: int = 0
var turn: int = 0
var sequence: Array[SequenceEntry] = []
## Spend gates of the shown sequence entries, from GATE_RESOLVED: true = lit, false = unlit. An entry that has not
## resolved its gate yet (or has none) is absent.
var gates: Dictionary[SequenceEntry, bool] = {}
var intents: Dictionary[Combatant, EnemyActionData] = {}
## The enemy the witch's plays aim at (mirrors [member CombatEngine.aim] through AIM_CHANGED).
var aim: Combatant = null
## The familiar is swallowed: gone from the stage, its meter locked (mirrors [method CombatEngine.familiar_swallowed]).
var familiar_swallowed: bool = false
var finished: bool = false
var won: bool = false


## Snapshot of an engine that has been set up but not started yet.
static func from_engine(engine: CombatEngine) -> CombatViewState:
	var state := CombatViewState.new()
	state.witch = engine.witch
	state._track(engine.witch)
	for enemy: Combatant in engine.enemies:
		state.enemies.append(enemy)
		state._track(enemy)
	state.hand = engine.hand.duplicate()
	state.draw_count = engine.draw_pile.size()
	state.discard_count = engine.discard_pile.size()
	state.exile_count = engine.exile_pile.size()
	state.mana = engine.mana
	state.moonlight_locked = engine.moonlight_locked
	state.fear = engine.fear
	state.sacrifice_price = engine.health_price()
	state.recent_loss = engine.recent_loss
	state.turn = engine.turn
	state.aim = engine.aim
	state.familiar_swallowed = engine.familiar_swallowed()
	return state


func _track(who: Combatant) -> void:
	var s := Shown.new()
	s.health = who.health
	s.max_health = who.max_health
	s.block = who.block
	s.attack_bonus = who.attack_bonus
	s.shield_charges = who.shield_charges
	s.stunned = who.stunned
	shown[who] = s
	for status: StatusEffect in who.statuses:
		s.statuses.append(_status_dict(status, status.stacks))


## A just-spawned enemy as it enters the fight: full health, no block, no statuses, its data's shield charges.
func _track_fresh(who: Combatant) -> void:
	var s := Shown.new()
	s.health = who.max_health
	s.max_health = who.max_health
	s.shield_charges = who.enemy_data.shield_charges if who.enemy_data != null else 0
	shown[who] = s


func _status_dict(status: StatusEffect, stacks: int) -> Dictionary:
	return {"id": status.id, "name": status.display_name, "stacks": stacks, "shows_stacks": status.shows_stacks, "icon": status.icon, "description": status.description, "persists": status.persists}


## Advances the shown state by one event.
func apply(event: CombatEvent) -> void:
	var target: Shown = shown.get(event.target) if event.target != null else null
	match event.type:
		CombatEvent.Type.PLAYER_TURN_STARTED:
			turn = event.amount
		CombatEvent.Type.CARDS_DRAWN:
			hand.append_array(event.cards)
			draw_count -= event.cards.size()
		CombatEvent.Type.PILE_RESHUFFLED:
			draw_count += discard_count
			discard_count = 0
		CombatEvent.Type.CARD_PLAYED, CombatEvent.Type.CARD_SACRIFICED:
			if event.hand_index >= 0 and event.hand_index < hand.size():
				hand.remove_at(event.hand_index)
			# A played card stays in the sequence until it breaks or clears (PRD dream-deck).
			if event.type == CombatEvent.Type.CARD_SACRIFICED:
				discard_count += 1
		CombatEvent.Type.HAND_DISCARDED:
			# End of the turn: the whole hand goes to the discard pile (SDD 6 FR-6).
			hand.clear()
			discard_count += event.amount
		CombatEvent.Type.SPORE_ATTACHED:
			if event.hand_index >= 0 and event.hand_index < hand.size():
				hand[event.hand_index] = event.card
		CombatEvent.Type.CARDS_ADDED:
			if event.text == "draw":
				draw_count += event.amount
			else:
				discard_count += event.amount
		CombatEvent.Type.MANA_CHANGED:
			mana = event.amount
		CombatEvent.Type.FEAR_CHANGED:
			fear = event.amount
		CombatEvent.Type.SACRIFICE_PRICE_CHANGED:
			sacrifice_price = event.amount
		CombatEvent.Type.RECENT_LOSS_CHANGED:
			recent_loss = event.amount
		CombatEvent.Type.HEALTH_SACRIFICED:
			if target != null:
				target.health = maxi(0, target.health - event.amount)
		CombatEvent.Type.MOONLIGHT_LOCKED:
			moonlight_locked = event.amount
		CombatEvent.Type.SEQUENCE_BROKEN, CombatEvent.Type.SEQUENCE_CLEARED:
			for entry: SequenceEntry in event.entries_removed:
				sequence.erase(entry)
				gates.erase(entry)
				# Ethereal cards are exiled (CARDS_EXILED follows), the others go to the discard pile.
				if not entry.is_enemy() and not entry.card.ethereal:
					discard_count += 1
		CombatEvent.Type.CARDS_EXILED:
			exile_count += event.amount
		CombatEvent.Type.ENTRY_ADDED:
			sequence.append(event.entry)
		CombatEvent.Type.GATE_RESOLVED:
			if event.entry != null and sequence.has(event.entry):
				gates[event.entry] = event.text == "lit"
		CombatEvent.Type.DAMAGE:
			if target != null:
				target.health = maxi(0, target.health - event.amount)
				target.block = maxi(0, target.block - event.blocked)
		CombatEvent.Type.BLOCK_GAINED:
			if target != null:
				target.block += event.amount
		CombatEvent.Type.BLOCK_CLEARED:
			if target != null:
				target.block = 0
		CombatEvent.Type.HEAL:
			if target != null:
				target.health = mini(target.max_health, target.health + event.amount)
		CombatEvent.Type.SECOND_WIND:
			if target != null:
				target.health = event.amount
		CombatEvent.Type.STATUS_APPLIED:
			if target != null and event.status != null:
				var at: int = target.find_status(event.status.id)
				if at >= 0:
					target.statuses[at]["stacks"] = event.amount
				else:
					target.statuses.append(_status_dict(event.status, event.amount))
		CombatEvent.Type.STATUS_CHANGED:
			if target != null and event.status != null:
				var at: int = target.find_status(event.status.id)
				if at >= 0:
					target.statuses[at]["stacks"] = event.amount
		CombatEvent.Type.ATTACK_BONUS_CHANGED:
			if target != null:
				target.attack_bonus = event.amount
		CombatEvent.Type.SHIELD_CHANGED:
			if target != null:
				target.shield_charges = event.amount
		CombatEvent.Type.STATUS_EXPIRED:
			if target != null and event.status != null:
				var at: int = target.find_status(event.status.id)
				if at >= 0:
					target.statuses.remove_at(at)
		CombatEvent.Type.ENEMY_DIED:
			if target != null:
				target.alive = false
				target.health = 0
			enemies.erase(event.target)
			intents.erase(event.target)
		CombatEvent.Type.ENEMY_SPAWNED:
			# A split (SDD 6 FR-32): shown from its data's fresh values, never the live combatant (the engine has
			# moved on by the time playback reaches this event). Its INTENT_CHANGED follows.
			if event.target != null and not enemies.has(event.target):
				enemies.insert(clampi(event.amount, 0, enemies.size()), event.target)
				_track_fresh(event.target)
		CombatEvent.Type.INTENT_CHANGED:
			if event.target != null and enemies.has(event.target):
				intents[event.target] = event.action
		CombatEvent.Type.STUNNED:
			if target != null:
				target.stunned = true
		CombatEvent.Type.PHASE_CHANGED:
			if target != null:
				target.stunned = false
		CombatEvent.Type.FAMILIAR_SWALLOWED:
			familiar_swallowed = true
		CombatEvent.Type.FAMILIAR_FREED:
			familiar_swallowed = false
		CombatEvent.Type.AIM_CHANGED:
			aim = event.target
		CombatEvent.Type.FIGHT_ENDED:
			finished = true
			won = event.text == "won"


## The FREE Moonlight the witch shows now (0 when she has none): the meter's big number.
func moonlight() -> int:
	var s: Shown = shown.get(witch)
	if s == null:
		return 0
	var at: int = s.find_status(&"moonlight")
	return int(s.statuses[at]["stacks"]) if at >= 0 else 0


## The shown spend gate of [param entry]: [constant SequenceEntry.GATE_NONE] (no gate, or not resolved yet), [constant SequenceEntry.GATE_LIT] or
## [constant SequenceEntry.GATE_UNLIT].
func gate_state(entry: SequenceEntry) -> int:
	if not gates.has(entry):
		return SequenceEntry.GATE_NONE
	return SequenceEntry.GATE_LIT if gates[entry] else SequenceEntry.GATE_UNLIT


## Describes the first difference to [param engine] (health, block, attack bonus, shield charges, statuses, piles, hand, mana,
## sequence and its lit / unlit spend gates, living enemies, aim, stun, swallowed familiar), or an empty string when the shown state matches. For tests.
func diff_against(engine: CombatEngine) -> String:
	if hand != engine.hand:
		return "hand differs"
	if draw_count != engine.draw_pile.size():
		return "draw count %d vs %d" % [draw_count, engine.draw_pile.size()]
	if discard_count != engine.discard_pile.size():
		return "discard count %d vs %d" % [discard_count, engine.discard_pile.size()]
	if exile_count != engine.exile_pile.size():
		return "exile count %d vs %d" % [exile_count, engine.exile_pile.size()]
	if mana != engine.mana:
		return "mana %d vs %d" % [mana, engine.mana]
	if turn != engine.turn:
		return "turn %d vs %d" % [turn, engine.turn]
	if moonlight_locked != engine.moonlight_locked:
		return "locked Moonlight %d vs %d" % [moonlight_locked, engine.moonlight_locked]
	if fear != engine.fear:
		return "fear %d vs %d" % [fear, engine.fear]
	if sacrifice_price != engine.health_price():
		return "sacrifice price %d vs %d" % [sacrifice_price, engine.health_price()]
	if recent_loss != engine.recent_loss:
		return "grey part %d vs %d" % [recent_loss, engine.recent_loss]
	if enemies != engine.enemies:
		return "living enemies differ"
	if aim != engine.aim:
		return "aim differs"
	if familiar_swallowed != engine.familiar_swallowed():
		return "swallowed familiar differs"
	if sequence != engine.sequence.entries:
		return "sequence differs (%d vs %d entries)" % [sequence.size(), engine.sequence.entries.size()]
	for i: int in sequence.size():
		var entry: SequenceEntry = sequence[i]
		var expected: int = entry.gate_state()
		if gate_state(entry) != expected:
			return "entry %d (%s): shown gate %d vs %d" % [i, entry.display_name(), gate_state(entry), expected]
	for who: Combatant in engine.all_combatants():
		var s: Shown = shown[who]
		if s.health != who.health or s.block != who.block:
			return "%s: shown hp/block %d/%d vs %d/%d" % [who.display_name, s.health, s.block, who.health, who.block]
		if s.attack_bonus != who.attack_bonus:
			return "%s: shown attack bonus %d vs %d" % [who.display_name, s.attack_bonus, who.attack_bonus]
		if s.shield_charges != who.shield_charges:
			return "%s: shown shield charges %d vs %d" % [who.display_name, s.shield_charges, who.shield_charges]
		if s.stunned != who.stunned:
			return "%s: shown stun differs" % who.display_name
		if s.statuses.size() != who.statuses.size():
			return "%s: status count" % who.display_name
		for i: int in s.statuses.size():
			if s.statuses[i]["id"] != who.statuses[i].id or s.statuses[i]["stacks"] != who.statuses[i].stacks:
				return "%s: status %s" % [who.display_name, who.statuses[i].id]
	for enemy: Combatant in engine.enemies:
		if intents.get(enemy) != enemy.next_action():
			return "%s: intent differs" % enemy.display_name
	return ""
