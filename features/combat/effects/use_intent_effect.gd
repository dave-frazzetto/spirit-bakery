class_name UseIntentEffect
extends CardEffect
## Slumber Party: the target uses its next action right now on a random other enemy (itself when alone), once per
## [member times_per]. Only the parts aimed at the witch happen (hits, debuffs), at full strength and with its Craving;
## block, heals, buffs, spawns and spores are skipped. Every use picks a new enemy ([method EffectContext.use_intent]).
## The target keeps its Tempted status and its own turn.

## How many times the target acts: this count (the cards in the sequence). None = once.
@export var times_per: CardEffect.Counter = CardEffect.Counter.NONE


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var times: int = 1 if times_per == CardEffect.Counter.NONE else c.count(times_per)
	for t: Combatant in c.resolve_targets(target).duplicate():
		for i: int in times:
			c.use_intent(t)


func describe() -> String:
	var per: String = CardEffect.per_phrase(times_per)
	return "It uses its next action on a random enemy" + (", once%s" % per if not per.is_empty() else "")


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return _with_condition(_lower_first(describe()))


func uses_target() -> bool:
	return true
