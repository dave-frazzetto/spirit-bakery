class_name DamageCalc
extends RefCounted
## The single damage pipeline for one hit (SDD 6 dreams card pool, "Damage order"; FR-9, FR-20). Node-free, static.
##
## (Block has its own, shorter pipeline, [method block_gain]: the base, then Frail.) Moonlight is a currency, not a
## bonus: it never adds to a hit or to block (ADR moonlight-is-a-per-turn-currency-spent-through-a-spend-gate).
## (base + flat bonuses (attack bonus trait, flat statuses such as
## Rally, Smitten on a charmed enemy's hits on other enemies)) x card multiplier x Sequence Might (the witch hitting someone else) x the witch's star percents (Desperation, Shellbreaker: added
## into one factor, the witch hitting an enemy) x Weak (the source's status factors),
## rounded once at the end (rounded down while a factor below 1 applies, else to the nearest), then the target's
## incoming hooks ([method Combatant.modify_incoming]). Block is applied afterwards by the caller.


## Damage of one hit from [param source] on [param target] before block. [param multiplier] is the card's own integer
## multiplier (1 = none).
static func hit(engine: CombatEngine, source: Combatant, target: Combatant, base: int, multiplier: int = 1) -> int:
	var flat: int = base + flat_bonus(source) + smitten_bonus(source, target)
	var value: float = float(maxi(0, flat)) * multiplier
	if source.is_witch and target != source and engine != null:
		value *= engine.sequence_multiplier()
		if not target.is_witch:
			# Desperation and Shellbreaker (Obi's stars): their percents add up into one factor.
			value *= 1.0 + float(engine.witch_damage_percent(target)) / 100.0
	var weak: float = weak_factor(source)
	value *= weak
	var rounded: int = floori(value + 1e-6) if weak < 1.0 else roundi(value)
	return target.modify_incoming(maxi(0, rounded))


## Damage [param source] would deal with a hit of [param base] before any target (no Sequence Might, no target hooks):
## flat bonuses, then Weak, rounded as in [method hit]. For intent previews of enemy attack rates.
static func outgoing(source: Combatant, base: int) -> int:
	var weak: float = weak_factor(source)
	var value: float = float(maxi(0, base + flat_bonus(source))) * weak
	return maxi(0, floori(value + 1e-6) if weak < 1.0 else roundi(value))


## Product of the source's statuses' [method StatusEffect.damage_factor] (Weak), never below 0.
static func weak_factor(source: Combatant) -> float:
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


## Smitten: a charmed enemy's hits on the other enemies deal its stacks more. 0 on the witch and for anybody else.
static func smitten_bonus(source: Combatant, target: Combatant) -> int:
	if source.is_witch or target.is_witch or source == target or not source.is_charmed():
		return 0
	var smitten: StatusEffect = source.find_status_of(SmittenStatus)
	return smitten.stacks if smitten != null else 0


## Flat damage the source adds to every hit: its attack bonus trait plus its statuses' flat bonuses.
static func flat_bonus(source: Combatant) -> int:
	var bonus: int = source.attack_bonus
	for status: StatusEffect in source.statuses:
		bonus += status.flat_damage_bonus()
	return bonus
