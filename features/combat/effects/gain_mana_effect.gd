class_name GainManaEffect
extends CardEffect
## Gain mana this turn (the witch only). A replayed card gains it again; Wake up gains it
## only when its spend gate paid ([member CardEffect.if_paid]).

@export_range(1, 9) var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.gain_mana(amount + c.bonus_of(self))


func describe() -> String:
	return "Gain %d mana" % amount


func paid_bonus_phrase() -> String:
	return "+%d mana" % paid_bonus if paid_bonus > 0 else ""
