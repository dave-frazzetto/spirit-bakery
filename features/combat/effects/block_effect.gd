class_name BlockEffect
extends CardEffect
## Gain block (absorbs damage, wears off at the start of its owner's turn).

@export_range(0, 99) var amount: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.gain_block(t, amount)


func describe() -> String:
	return "Gain %d block%s" % [amount, EffectText.target_phrase(target)]
