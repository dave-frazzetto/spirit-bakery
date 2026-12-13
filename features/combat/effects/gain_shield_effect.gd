class_name GainShieldEffect
extends CardEffect
## Shield charges (SDD 6 dreams card pool FR-32, the Shielded archetype): the target gains [member amount] charges.
## Each hit on it spends one charge and deals 0, whatever its size; a Sweep is one hit per enemy; charges persist
## across turns; Eclipse's halving and Poison ignore them.

## Shield charges gained per application.
@export_range(1, 99) var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.gain_shield(t, amount)


func describe() -> String:
	match target:
		Targeting.Rule.SELF, Targeting.Rule.INHERIT:
			return "Gain %d Shield" % amount
	return "Give %d Shield%s" % [amount, EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
