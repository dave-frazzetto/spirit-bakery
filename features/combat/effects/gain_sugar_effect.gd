class_name GainSugarEffect
extends CardEffect
## Gain Sugar tokens (combat-only counter, no cap, resets each fight).

@export_range(1, 99) var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.gain_sugar(t, amount)


func describe() -> String:
	return "Gain %d Sugar" % amount
