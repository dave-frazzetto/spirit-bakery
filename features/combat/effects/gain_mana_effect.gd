class_name GainManaEffect
extends CardEffect
## Gain mana this turn (the witch only). Usually Once, so a replayed card does not refill the pool.

@export_range(1, 9) var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	EffectText.cast(ctx).gain_mana(amount)


func describe() -> String:
	return "Gain %d mana" % amount
