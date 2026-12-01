class_name EffectContext
extends RefCounted
## What an effect sees while it resolves (the `ctx` argument of [method CardEffect.apply]). Resolves
## target RULES to combatants at resolution time and applies the primitive operations (damage, block,
## heal, draw, Sugar, status), recording an event for each. Effects never touch the engine directly.

var engine: CombatEngine
## The combatant the effect belongs to (the witch for cards, the acting enemy for enemy actions).
var source: Combatant
## Rule used by effects whose own target is INHERIT.
var default_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
var entry: SequenceEntry
var replay: bool = false


func _init(owner_engine: CombatEngine, from: Combatant, rule: Targeting.Rule, seq_entry: SequenceEntry = null, is_replay: bool = false) -> void:
	engine = owner_engine
	source = from
	default_rule = rule
	entry = seq_entry
	replay = is_replay


## Resolves a rule to living combatants, relative to the source (see Targeting). With one enemy left
## OPPONENT_SECOND falls back to the front enemy; OPPONENT_BACK hits whoever is last.
func resolve_targets(rule: Targeting.Rule) -> Array[Combatant]:
	if rule == Targeting.Rule.INHERIT:
		rule = default_rule
	if rule == Targeting.Rule.INHERIT:
		rule = Targeting.Rule.OPPONENT_FRONT
	var opponents: Array[Combatant] = engine.opponents_of(source)
	var allies: Array[Combatant] = engine.allies_of(source)
	var out: Array[Combatant] = []
	match rule:
		Targeting.Rule.SELF:
			if source.is_alive():
				out.append(source)
		Targeting.Rule.OPPONENT_FRONT:
			if not opponents.is_empty():
				out.append(opponents[0])
		Targeting.Rule.OPPONENT_SECOND:
			if not opponents.is_empty():
				out.append(opponents[1] if opponents.size() > 1 else opponents[0])
		Targeting.Rule.OPPONENT_BACK:
			if not opponents.is_empty():
				out.append(opponents[opponents.size() - 1])
		Targeting.Rule.OPPONENT_ALL:
			out.append_array(opponents)
		Targeting.Rule.OPPONENT_BEHIND_FRONT:
			out.append_array(opponents.slice(1))
		Targeting.Rule.ALLY_MOST_DAMAGED:
			var best: Combatant = null
			for ally: Combatant in allies:
				if best == null or ally.missing_health() > best.missing_health():
					best = ally
			if best != null:
				out.append(best)
		Targeting.Rule.ALLY_ALL:
			out.append_array(allies)
	return out


func _event(type: CombatEvent.Type, target: Combatant = null, amount: int = 0) -> CombatEvent:
	var event := CombatEvent.make(type)
	event.source = source
	event.target = target
	event.amount = amount
	event.entry = entry
	event.entry_index = engine.sequence.index_of(entry) if entry != null else -1
	event.replay = replay
	return event


## Damage passes the source's outgoing hooks, the target's incoming hooks, then block.
func deal_damage(target: Combatant, base_amount: int) -> void:
	if not target.is_alive() or engine.outcome != CombatEngine.Outcome.ONGOING:
		return
	var amount: int = target.modify_incoming(source.modify_outgoing(base_amount))
	var lost_blocked: Vector2i = target.take_damage(amount)
	var event: CombatEvent = _event(CombatEvent.Type.DAMAGE, target, lost_blocked.x)
	event.blocked = lost_blocked.y
	engine.record(event)
	if not target.is_alive():
		engine.handle_death(target)


func gain_block(target: Combatant, amount: int) -> void:
	if not target.is_alive() or amount <= 0:
		return
	target.block += amount
	engine.record(_event(CombatEvent.Type.BLOCK_GAINED, target, amount))


func heal(target: Combatant, amount: int) -> void:
	if not target.is_alive():
		return
	engine.record(_event(CombatEvent.Type.HEAL, target, target.heal(amount)))


func gain_sugar(target: Combatant, amount: int) -> void:
	if amount <= 0:
		return
	target.sugar += amount
	engine.record(_event(CombatEvent.Type.SUGAR_GAINED, target, amount))


## Removes up to [param amount] Sugar from the source. Returns how much was spent.
func spend_sugar(amount: int) -> int:
	var spent: int = mini(amount, source.sugar)
	if spent <= 0:
		return 0
	source.sugar -= spent
	engine.record(_event(CombatEvent.Type.SUGAR_SPENT, source, spent))
	return spent


func apply_status(target: Combatant, template: StatusEffect) -> void:
	if not target.is_alive() or template == null:
		return
	var applied: StatusEffect = target.add_status(template)
	var event: CombatEvent = _event(CombatEvent.Type.STATUS_APPLIED, target, applied.duration)
	event.status = applied
	engine.record(event)


## Draws for the witch (enemies cannot draw). Subject to the per-turn effect-draw cap.
func draw(count: int) -> void:
	if source.is_witch:
		engine.draw_cards(count, true)


func fail(reason: String) -> void:
	var event: CombatEvent = _event(CombatEvent.Type.EFFECT_FAILED)
	event.text = reason
	engine.record(event)
