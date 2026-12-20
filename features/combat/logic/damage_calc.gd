class_name DamageCalc
extends RefCounted
## The single damage pipeline for one hit (SDD 6 dreams card pool, "Damage order"; FR-9, FR-20). Node-free, static.
##
## (Block has its own, shorter pipeline, [method block_gain]: the base, then Frail.) The Moonlight meter is not a
## bonus: it never adds to a hit or to block (PRD new-moonlight-meter FR-8).
## (base + flat bonuses (attack bonus trait, flat statuses such as
## Rally, Craving on a Tempted enemy's hits on itself or other enemies)) x card multiplier x Sequence Might (the witch hitting someone else) x the witch's star percents (Desperation, Shellbreaker: added
## into one factor, the witch hitting an enemy) x Frail (the source's status factors) x 0.5 for a Tempted enemy's action,
## rounded once at the end (rounded down while a factor below 1 applies, else to the nearest), then the target's
## incoming hooks ([method Combatant.modify_incoming]). Block is applied afterwards by the caller.

## A Tempted enemy's hit factor when its status cannot be read (tunable per status: [member TemptStatus.hit_factor]).
const TEMPTED_FACTOR: float = 0.5


## Damage of one hit from [param source] on [param target] before block. [param multiplier] is the card's own integer
## multiplier (1 = none). [param tempted]: the hit belongs to a Tempted enemy's action (ADR
## tempt-hits-the-witch-and-a-second-target-at-half): Craving joins the flat bonuses on any target but the witch, and the
## hit is lowered by [method tempt_hit_factor], rounded down with Frail.
static func hit(engine: CombatEngine, source: Combatant, target: Combatant, base: int, multiplier: int = 1, tempted: bool = false) -> int:
	var flat: int = base + flat_bonus(source) + (craving_bonus(source, target) if tempted else 0)
	var value: float = float(maxi(0, flat)) * multiplier
	if source.is_witch and target != source and engine != null:
		value *= engine.sequence_multiplier()
		if not target.is_witch:
			# Desperation and Shellbreaker (Obi's stars): their percents add up into one factor.
			value *= 1.0 + float(engine.witch_damage_percent(target)) / 100.0
	var cut: float = damage_factor(source)
	if tempted:
		cut *= tempt_hit_factor(source)
	value *= cut
	var rounded: int = floori(value + 1e-6) if cut < 1.0 else roundi(value)
	return target.modify_incoming(maxi(0, rounded))


## Damage [param source] would deal with a hit of [param base] before any target (no Sequence Might, no target hooks):
## flat bonuses, then Frail, rounded as in [method hit]. For intent previews of enemy attack rates.
static func outgoing(source: Combatant, base: int) -> int:
	var cut: float = damage_factor(source)
	var value: float = float(maxi(0, base + flat_bonus(source))) * cut
	return maxi(0, floori(value + 1e-6) if cut < 1.0 else roundi(value))


## Product of the source's statuses' [method StatusEffect.damage_factor] (Frail), never below 0.
static func damage_factor(source: Combatant) -> float:
	var factor: float = 1.0
	for status: StatusEffect in source.statuses:
		factor *= status.damage_factor()
	return maxf(0.0, factor)


## Block [param gainer] really gains from [param amount]: the product of the gainer's statuses'
## [method StatusEffect.block_factor] (Frail, never below 0) applies, rounded down while that factor is below 1; never
## below 0. Frail is read from the combatant GAINING the block, whoever gives it: the witch's Frail cuts her block, an
## enemy's Frail cuts the block it receives (its own or a Tank ally's). The one block formula, used by
## [method EffectContext.gain_block] and the intent forecast ([method CombatEngine.intent_block]).
static func block_gain(gainer: Combatant, amount: int) -> int:
	var factor: float = block_factor(gainer)
	if factor < 1.0:
		return maxi(0, floori(amount * factor + 1e-6))
	return maxi(0, amount)


## Product of the gainer's statuses' [method StatusEffect.block_factor] (Frail), never below 0.
static func block_factor(gainer: Combatant) -> float:
	var factor: float = 1.0
	for status: StatusEffect in gainer.statuses:
		factor *= status.block_factor()
	return maxf(0.0, factor)


## Factor on a Tempted [param source]'s hits: its [member TemptStatus.hit_factor] ([constant TEMPTED_FACTOR] without one).
static func tempt_hit_factor(source: Combatant) -> float:
	var tempt: TemptStatus = source.find_status_of(TemptStatus) as TemptStatus
	return tempt.hit_factor if tempt != null else TEMPTED_FACTOR


## Craving: a Tempted enemy's hits on itself or the other enemies deal its stacks more. 0 on the witch and for anybody else.
static func craving_bonus(source: Combatant, target: Combatant) -> int:
	if source.is_witch or target.is_witch or not source.is_tempted():
		return 0
	var craving: StatusEffect = source.find_status_of(CravingStatus)
	return craving.stacks if craving != null else 0


## Flat damage the source adds to every hit: its attack bonus trait plus its statuses' flat bonuses.
static func flat_bonus(source: Combatant) -> int:
	var bonus: int = source.attack_bonus
	for status: StatusEffect in source.statuses:
		bonus += status.flat_damage_bonus()
	return bonus
