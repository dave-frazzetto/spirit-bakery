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
## Whether an echo already fired during this resolution while it was itself an echo ([member echo_depth] > 0): inside an
## echo a card echoes at most ONE earlier card, once, so a card with several echoes (a cauldron merge of Channels) keeps
## the chain linear instead of branching ([EchoEffect]).
var echoed_inside: bool = false
## Index in [member CombatEngine.enemies] where spawns go (-1 = right behind a living source, else at the back). Set to
## the dead enemy's old place for on-death effects, so a split takes its place.
var spawn_at: int = -1
## Moonlight meter (PRD new-moonlight-meter): whether the entry's spend gate ([SpendMoonlightEffect]) is lit on THIS
## resolution. It pays once, when the card is played, and stores the result on the entry
## ([member SequenceEntry.gate_paid]); on every replay the gate copies it back here. Effects after the gate read it
## ([member CardEffect.if_paid], [member CardEffect.paid_bonus]).
var paid: bool = false
## Whether a hit of this resolution defeated an enemy (the KILLED condition, Shooting Star).
var killed: bool = false
## This resolution is a Tempted enemy's action (ADR tempt-hits-the-witch-and-a-second-target-at-half): its hits on the witch
## also strike a second target ([method tempt_target]), every hit at half ([method DamageCalc.hit]); its debuffs on the
## witch are split at half, rounded up; its block does nothing. Set by the engine for the enemy's action only.
var tempted: bool = false
## The second target picked for this Tempted action (one pick per action, picked again only once it is dead).
var _tempt_target: Combatant = null
## This resolution is an enemy's action turned on the other enemies by a card ([method use_intent]): every rule that would
## pick the witch picks [method tempt_target] instead. Unlike [member tempted], nothing is halved.
var redirected: bool = false


func _init(owner_engine: CombatEngine, from: Combatant, rule: Targeting.Rule, seq_entry: SequenceEntry = null, is_replay: bool = false) -> void:
	engine = owner_engine
	source = from
	default_rule = rule
	entry = seq_entry
	replay = is_replay


## Whether [param effect] happens on this resolution: its timing allows it ([method CardEffect.happens]), its condition
## does too ([method CardEffect.condition_allows], read now) and, for an
## [member CardEffect.if_paid] effect, the spend gate paid. A gate forgets the previous gate's payment first, so every
## paid effect belongs to the nearest gate before it (a merged card with two gates keeps them apart).
func runs(effect: CardEffect) -> bool:
	if effect is SpendMoonlightEffect:
		paid = false
	if not effect.happens(replay) or (effect.if_paid and not paid) or (effect.unless_paid and paid):
		return false
	return effect.when == CardEffect.Condition.ALWAYS or effect.condition_allows(facts())


## What the conditions of effects read ([method CardEffect.condition_met]), as it is right now.
func facts() -> Dictionary:
	var out: Dictionary = engine.condition_facts(source)
	out["position"] = count(CardEffect.Counter.SEQUENCE_CARD)
	out["killed"] = killed
	return out


## The number [param effect] works with now: [param base], or its better one while its condition holds.
func number_of(effect: CardEffect, base: int) -> int:
	return effect.number_for(base, facts()) if effect.swaps_number() else base


## The bonus of [param effect] on this resolution: its [member CardEffect.paid_bonus] while the gate paid, else 0.
func bonus_of(effect: CardEffect) -> int:
	return effect.paid_bonus if paid else 0


## Resolves a rule to living combatants, relative to the source (see Targeting). With one enemy left
## OPPONENT_SECOND falls back to the front enemy; OPPONENT_BACK hits whoever is last. For the witch OPPONENT_FRONT
## is her aimed enemy ([method CombatEngine.aimed_enemy]), re-read on every effect.
func resolve_targets(rule: Targeting.Rule) -> Array[Combatant]:
	if rule == Targeting.Rule.INHERIT:
		rule = default_rule
	if rule == Targeting.Rule.INHERIT:
		rule = Targeting.Rule.OPPONENT_FRONT
	if redirected and Targeting.hits_opponents(rule):
		var redirect: Array[Combatant] = []
		var other: Combatant = tempt_target()
		if other != null:
			redirect.append(other)
		return redirect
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


## The second target of this Tempted action: picked once ([method CombatEngine.pick_tempt_target]: another living enemy at
## random, else the source itself) and kept for every later hit and debuff of the action; picked again only when it died.
## Null when nobody is left.
func tempt_target() -> Combatant:
	if _tempt_target == null or not _tempt_target.is_alive():
		_tempt_target = engine.pick_tempt_target(source)
	return _tempt_target


## Whether [param target] is the witch hit by a Tempted action: its hit or debuff then reaches a second target too.
func tempt_splits(target: Combatant) -> bool:
	return tempted and target == engine.witch


## [param enemy] uses its next action now on another enemy picked at random (itself when alone), from the tempt stream. Only
## the effects aimed at the witch happen, at full strength. Its action loop does not advance: its own turn still comes.
func use_intent(enemy: Combatant) -> void:
	var action: EnemyActionData = enemy.next_action()
	if action == null or not enemy.is_alive():
		return
	var ctx := EffectContext.new(engine, enemy, action.target_rule, entry)
	ctx.redirected = true
	for effect: CardEffect in action.effects:
		if engine.outcome != CombatEngine.Outcome.ONGOING or not enemy.is_alive():
			break
		if effect == null or not effect.uses_target() or not Targeting.hits_opponents(Targeting.effective(effect.target, action.target_rule)):
			continue
		if ctx.runs(effect):
			effect.apply(ctx)
	killed = killed or ctx.killed


## An event carrying this context's source, entry, entry index and replay flag.
func make_event(type: CombatEvent.Type, target: Combatant = null, amount: int = 0) -> CombatEvent:
	return _event(type, target, amount)


func _event(type: CombatEvent.Type, target: Combatant = null, amount: int = 0) -> CombatEvent:
	var event := CombatEvent.make(type)
	event.source = source
	event.target = target
	event.amount = amount
	event.entry = entry
	event.entry_index = engine.sequence.index_of(entry) if entry != null else -1
	event.replay = replay
	return event


## One hit through the single damage pipeline ([method DamageCalc.hit]: flat bonuses, card [param multiplier],
## Sequence Might, Frail, the target's incoming hooks), then block. A hit on a sleeping combatant wakes it first; only a
## hit with the Rude Awakening ability ([param awakening_bonus] above 0) adds that bonus to the base damage. The hit
## wakes it even when block absorbs everything.
## Every call is one hit (each target of a Sweep, each hit of a multi-hit). A target with shield charges (SDD 6 FR-32)
## spends one and takes nothing, whatever the hit's size (a 0-damage hit such as Moonfall's at 0 Moonlight spends one
## too): SHIELD_CHANGED "spent" instead of DAMAGE, block untouched, no death or phase-two check.
func deal_damage(target: Combatant, base_amount: int, awakening_bonus: int = 0, multiplier: int = 1) -> void:
	if not target.is_alive() or engine.outcome != CombatEngine.Outcome.ONGOING:
		return
	if target.is_asleep():
		wake(target, awakening_bonus)
		base_amount += awakening_bonus
	if redirected:
		base_amount += DamageCalc.craving_bonus(source, target)
	if _land(target, DamageCalc.hit(engine, source, target, base_amount, multiplier, tempted)):
		_hit_was_stopped(target)


## A hit of [param amount] reaches [param target]: one shield charge eats it, else block and then health take it, with the
## death and phase-two checks. [param status] is the status dealing it (Recoil), null for a plain hit. Returns whether shield
## or block stopped it, even partly.
func _land(target: Combatant, amount: int, status: StatusEffect = null) -> bool:
	if target.shield_charges > 0:
		target.shield_charges -= 1
		var used: CombatEvent = _event(CombatEvent.Type.SHIELD_CHANGED, target, target.shield_charges)
		used.text = "spent"
		engine.record(used)
		return true
	var lost_blocked: Vector2i = target.take_damage(amount)
	var event: CombatEvent = _event(CombatEvent.Type.DAMAGE, target, lost_blocked.x)
	event.blocked = lost_blocked.y
	event.status = status
	engine.record(event)
	if target.is_witch:
		engine.witch_lost(lost_blocked.x)
		# Of the damage she takes only enemy hits fill Fear: a status and the witch's own cards (spores) do not.
		if not source.is_witch and status == null and lost_blocked.x > 0:
			engine.gain_fear(entry)
	if not target.is_alive():
		killed = killed or not target.is_witch
		engine.handle_death(target)
	elif target.should_enter_phase_two():
		engine.reach_phase_two(target)
	return lost_blocked.y > 0


## A hit of [member source] was stopped, even partly, by the block or shield of [param target]. On the witch it counts for
## the cards that read [member CombatEngine.hits_stopped] (Snow Angel, Payback Pillow), and her Recoil hurts the
## attacker: a plain hit of its stacks, with none of her bonuses, that never causes another Recoil.
func _hit_was_stopped(target: Combatant) -> void:
	if not target.is_witch or source.is_witch:
		return
	engine.hits_stopped += 1
	var recoil: StatusEffect = target.find_status_of(RecoilStatus)
	if recoil == null or not source.is_alive() or engine.outcome != CombatEngine.Outcome.ONGOING:
		return
	EffectContext.new(engine, target, Targeting.Rule.SELF)._land(source, recoil.stacks, recoil)


## The block of [param target] is gone (Pillow Avalanche). Nothing is recorded when it had none.
func lose_block(target: Combatant) -> void:
	if target.block <= 0:
		return
	engine.record(_event(CombatEvent.Type.BLOCK_CLEARED, target, target.block))
	target.block = 0


## [param target] loses [param amount] health directly (Eclipse's halving, SDD 6 FR-21): no damage pipeline, no
## bonuses, ignores block. Records DAMAGE (blocked 0) and runs the death and phase-two checks.
## Shield charges never stop it and are not spent (SDD 6 FR-32: halving ignores them).
func lose_health(target: Combatant, amount: int, status: StatusEffect = null) -> void:
	if not target.is_alive() or engine.outcome != CombatEngine.Outcome.ONGOING:
		return
	var lost: int = clampi(amount, 0, target.health)
	target.health -= lost
	var event: CombatEvent = _event(CombatEvent.Type.DAMAGE, target, lost)
	event.status = status
	engine.record(event)
	if target.is_witch:
		engine.witch_lost(lost)
	if not target.is_alive():
		engine.handle_death(target)
	elif target.should_enter_phase_two():
		engine.reach_phase_two(target)


## The witch spends Moonlight (only a witch source); false when she has too little and nothing was spent.
func spend_moonlight(amount: int) -> bool:
	if not source.is_witch:
		return false
	return engine.spend_moonlight(amount, entry)


## Sets the discount on the witch's next card play (only a witch source; [method CombatEngine.set_cost_discount]).
func set_cost_discount(amount: int) -> void:
	if source.is_witch:
		engine.set_cost_discount(amount, entry)


## Wakes a sleeping combatant (records WOKEN with [param bonus] as the Rude Awakening damage, then the Sleep wearing
## off). Does nothing when it is awake.
func wake(target: Combatant, bonus: int = 0) -> void:
	var sleep: StatusEffect = target.remove_status_of(SleepStatus)
	if sleep == null:
		return
	engine.record(_event(CombatEvent.Type.WOKEN, target, bonus))
	var expired: CombatEvent = _event(CombatEvent.Type.STATUS_EXPIRED, target, 0)
	expired.status = sleep
	engine.record(expired)


## [param target] gains [param amount] block, then Frail cuts it ([method DamageCalc.block_gain]). Every block path (cards, enemy block, block given to allies,
## the witch passive start block) goes through here. Nothing is recorded when no block is left to gain.
## A Tempted enemy's action gains no block at all.
func gain_block(target: Combatant, amount: int) -> void:
	if not target.is_alive() or tempted:
		return
	amount = DamageCalc.block_gain(target, amount)
	if amount <= 0:
		return
	target.block += amount
	engine.record(_event(CombatEvent.Type.BLOCK_GAINED, target, amount))


## [param target] gains [param amount] shield charges (SHIELD_CHANGED "gained", amount = the charges now).
func gain_shield(target: Combatant, amount: int) -> void:
	if not target.is_alive() or amount <= 0:
		return
	target.shield_charges += amount
	var event: CombatEvent = _event(CombatEvent.Type.SHIELD_CHANGED, target, target.shield_charges)
	event.text = "gained"
	engine.record(event)


## Removes up to [param count] shield charges from [param target] (not a hit): one SHIELD_CHANGED "spent" per charge removed,
## amount = the charges left. Nothing is recorded when it has none.
func strip_shield(target: Combatant, count: int) -> void:
	if not target.is_alive():
		return
	for i: int in count:
		if target.shield_charges <= 0:
			return
		target.shield_charges -= 1
		var event: CombatEvent = _event(CombatEvent.Type.SHIELD_CHANGED, target, target.shield_charges)
		event.text = "spent"
		engine.record(event)


## Removes every debuff ([method StatusEffect.is_debuff]) of [param target]: one STATUS_EXPIRED each. Other statuses
## (Moonlight, buffs) stay.
func cleanse(target: Combatant) -> void:
	for status: StatusEffect in target.statuses.duplicate():
		if not status.is_debuff():
			continue
		target.statuses.erase(status)
		var expired: CombatEvent = _event(CombatEvent.Type.STATUS_EXPIRED, target, 0)
		expired.status = status
		engine.record(expired)


func heal(target: Combatant, amount: int) -> void:
	if not target.is_alive():
		return
	# Under Oni's rules the witch only gets back what she lost recently, and every heal uses that part up.
	var limited: bool = target.is_witch and engine.heals_recent_loss_only()
	if limited:
		amount = mini(amount, engine.recent_loss)
	var restored: int = target.heal(amount)
	engine.record(_event(CombatEvent.Type.HEAL, target, restored))
	if limited:
		engine.set_recent_loss(engine.recent_loss - restored)


## Adds mana to the pool (the witch only, during her turn).
func gain_mana(amount: int) -> void:
	if not source.is_witch or amount <= 0:
		return
	engine.gain_mana(amount)


## Applies [param stacks] stacks of a runtime copy of [param template] (STATUS_APPLIED, amount = the stack count
## after applying). An immune target records EFFECT_FAILED instead.
func apply_status(target: Combatant, template: StatusEffect, stacks: int = 1) -> void:
	if not target.is_alive() or template == null:
		return
	var applied: StatusEffect = target.add_status(template, stacks)
	if applied == null:
		var failed: CombatEvent = _event(CombatEvent.Type.EFFECT_FAILED, target)
		failed.text = "Immune to %s" % template.display_name
		failed.status = template
		engine.record(failed)
		return
	var event: CombatEvent = _event(CombatEvent.Type.STATUS_APPLIED, target, applied.stacks)
	event.status = applied
	engine.record(event)


## Raises the target's permanent attack bonus trait (Swell) by [param amount] (ATTACK_BONUS_CHANGED, amount = the new
## total).
func gain_attack_bonus(target: Combatant, amount: int) -> void:
	if not target.is_alive() or amount == 0:
		return
	target.attack_bonus += amount
	engine.record(_event(CombatEvent.Type.ATTACK_BONUS_CHANGED, target, target.attack_bonus))


## Draws for the witch (enemies cannot draw). Bounded only by the piles.
func draw(count: int) -> void:
	if source.is_witch and count > 0:
		engine.draw_cards(count)


## Shuffles [param count] copies of [param card] into the witch's draw pile, or puts them on the discard pile.
func add_cards(card: CardData, count: int, into_draw_pile: bool) -> void:
	if card == null or count <= 0:
		return
	engine.add_cards(card, count, into_draw_pile, source)


## Attaches [param spore] to [param count] cards of the witch's deck.
func attach_spores(spore: CardData, count: int) -> void:
	if spore == null or count <= 0:
		return
	engine.attach_spores(spore, count, source)


## Spawns [param count] copies of [param data] ([method CombatEngine.spawn_enemies]): at [member spawn_at] when set,
## else right behind a living enemy source, else at the back. A witch source fails (only enemies spawn).
func spawn_enemies(data: EnemyData, count: int) -> void:
	if data == null or count <= 0:
		return
	if source.is_witch:
		fail("Only enemies can spawn")
		return
	var at: int = spawn_at
	if at < 0:
		var own: int = engine.enemies.find(source)
		at = own + 1 if own >= 0 else engine.enemies.size()
	engine.spawn_enemies(data, count, at, source)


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
		CardEffect.Counter.TEMPTED_ENEMY:
			return engine.enemies.filter(func(c: Combatant) -> bool: return c.is_tempted()).size()
		CardEffect.Counter.HAND_OTHER:
			return entry.hand_others if entry != null else 0
		CardEffect.Counter.LIVING_ENEMY:
			return engine.enemies.size()
		CardEffect.Counter.SEQUENCE_POSITION:
			var at: int = engine.sequence.index_of(entry) if entry != null else -1
			return at + 1 if at >= 0 else 1
		CardEffect.Counter.BLOCK:
			return source.block
		CardEffect.Counter.HITS_STOPPED:
			return engine.hits_stopped
	return 0


func fail(reason: String) -> void:
	var event: CombatEvent = _event(CombatEvent.Type.EFFECT_FAILED)
	event.text = reason
	engine.record(event)
