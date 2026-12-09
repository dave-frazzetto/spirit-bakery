class_name EffectContext
extends RefCounted
## What an effect sees while it resolves (the `ctx` argument of [method CardEffect.apply]). Resolves
## target RULES to combatants at resolution time and applies the primitive operations (damage, block,
## heal, draw, mana, status, sleep), recording an event for each. Effects never touch the engine directly.

var engine: CombatEngine
## The combatant the effect belongs to (the witch for cards, the acting enemy for enemy actions).
var source: Combatant
## Rule used by effects whose own target is INHERIT.
var default_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
var entry: SequenceEntry
var replay: bool = false
## How deep in a chain of Echoes this resolution is (0 = a normal resolution), see [method CombatEngine.resolve_again].
var echo_depth: int = 0


func _init(owner_engine: CombatEngine, from: Combatant, rule: Targeting.Rule, seq_entry: SequenceEntry = null, is_replay: bool = false) -> void:
	engine = owner_engine
	source = from
	default_rule = rule
	entry = seq_entry
	replay = is_replay


## Resolves a rule to living combatants, relative to the source (see Targeting). With one enemy left
## OPPONENT_SECOND falls back to the front enemy; OPPONENT_BACK hits whoever is last. For the witch OPPONENT_FRONT
## is her aimed enemy ([method CombatEngine.aimed_enemy]), re-read on every effect.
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
			# The witch's front-targeted effects hit her aimed enemy (PRD dream-deck "chain aim").
			var aimed: Combatant = engine.aimed_enemy() if source.is_witch else null
			if aimed != null:
				out.append(aimed)
			elif not opponents.is_empty():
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
		Targeting.Rule.ALLY_FRONT:
			for ally: Combatant in allies:
				if ally != source:
					out.append(ally)
					break
			if out.is_empty() and source.is_alive():
				out.append(source)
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


## Damage passes the source's outgoing hooks (for the witch hitting someone else also the sequence hooks, with the
## player cards in the sequence), the target's incoming hooks, then block. A hit on a sleeping
## combatant wakes it first; only a hit with the Rude Awakening ability ([param awakening_bonus] above 0) adds that
## bonus to the damage. The hit wakes it even when block absorbs everything.
func deal_damage(target: Combatant, base_amount: int, awakening_bonus: int = 0) -> void:
	if not target.is_alive() or engine.outcome != CombatEngine.Outcome.ONGOING:
		return
	if target.is_asleep():
		wake(target, awakening_bonus)
		base_amount += awakening_bonus
	# The witch's hits on others see the sequence length (familiar stars' sequence damage); self-damage does not.
	var sequence_cards: int = count(CardEffect.Counter.SEQUENCE_CARD) if source.is_witch and target != source else 0
	var amount: int = target.modify_incoming(source.modify_outgoing(base_amount, sequence_cards))
	var lost_blocked: Vector2i = target.take_damage(amount)
	var event: CombatEvent = _event(CombatEvent.Type.DAMAGE, target, lost_blocked.x)
	event.blocked = lost_blocked.y
	engine.record(event)
	if not target.is_alive():
		engine.handle_death(target)
	elif target.should_enter_phase_two():
		engine.enter_phase_two(target)


## Wakes a sleeping combatant (records WOKEN with [param bonus] as the Rude Awakening damage, then the Sleep wearing
## off) and gives it its [member EnemyData.wake_status]. Does nothing when it is awake.
func wake(target: Combatant, bonus: int = 0) -> void:
	var sleep: StatusEffect = target.remove_status_of(SleepStatus)
	if sleep == null:
		return
	engine.record(_event(CombatEvent.Type.WOKEN, target, bonus))
	var expired: CombatEvent = _event(CombatEvent.Type.STATUS_EXPIRED, target, 0)
	expired.status = sleep
	engine.record(expired)
	if target.enemy_data != null and target.enemy_data.wake_status != null:
		apply_status(target, target.enemy_data.wake_status)


func gain_block(target: Combatant, amount: int) -> void:
	if not target.is_alive() or amount <= 0:
		return
	target.block += amount
	engine.record(_event(CombatEvent.Type.BLOCK_GAINED, target, amount))


func heal(target: Combatant, amount: int) -> void:
	if not target.is_alive():
		return
	engine.record(_event(CombatEvent.Type.HEAL, target, target.heal(amount)))


## Adds mana to the pool (the witch only, during her turn).
func gain_mana(amount: int) -> void:
	if not source.is_witch or amount <= 0:
		return
	engine.gain_mana(amount)


## Applies a runtime copy of [param template] ([param duration] > 0 overrides its duration). An immune target
## records EFFECT_FAILED instead.
func apply_status(target: Combatant, template: StatusEffect, duration: int = 0) -> void:
	if not target.is_alive() or template == null:
		return
	var applied: StatusEffect = target.add_status(template, duration)
	if applied == null:
		var failed: CombatEvent = _event(CombatEvent.Type.EFFECT_FAILED, target)
		failed.text = "Immune to %s" % template.display_name
		failed.status = template
		engine.record(failed)
		return
	var event: CombatEvent = _event(CombatEvent.Type.STATUS_APPLIED, target, applied.duration)
	event.status = applied
	engine.record(event)


## Draws for the witch (enemies cannot draw). Subject to the per-turn effect-draw cap.
func draw(count: int) -> void:
	if source.is_witch:
		engine.draw_cards(count, true)


## Shuffles [param count] copies of [param card] into the witch's draw pile, or puts them on the discard pile.
func add_cards(card: CardData, count: int, into_draw_pile: bool) -> void:
	if card == null or count <= 0:
		return
	if source.is_charmed():
		fail("Charmed: its spores scatter")
		return
	engine.add_cards(card, count, into_draw_pile, source)


## Attaches [param spore] to [param count] cards of the witch's deck. A charmed enemy's spores scatter.
func attach_spores(spore: CardData, count: int) -> void:
	if spore == null or count <= 0:
		return
	if source.is_charmed():
		fail("Charmed: its spores scatter")
		return
	engine.attach_spores(spore, count, source)


## The current value of a bonus counter (see [enum CardEffect.Counter]).
func count(counter: CardEffect.Counter) -> int:
	match counter:
		CardEffect.Counter.SEQUENCE_CARD:
			var n: int = 0
			for e: SequenceEntry in engine.sequence.entries:
				if not e.is_enemy():
					n += 1
			return n
		CardEffect.Counter.SLEEPING_ENEMY:
			return engine.enemies.filter(func(c: Combatant) -> bool: return c.is_asleep()).size()
		CardEffect.Counter.CHARMED_ENEMY:
			return engine.enemies.filter(func(c: Combatant) -> bool: return c.is_charmed()).size()
	return 0


func fail(reason: String) -> void:
	var event: CombatEvent = _event(CombatEvent.Type.EFFECT_FAILED)
	event.text = reason
	engine.record(event)
