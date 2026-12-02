class_name BlockEffect
extends CardEffect
## Gain block (absorbs damage, wears off at the start of its owner's turn). An optional counter adds
## [member bonus_amount] per counted thing.

@export_range(0, 99) var amount: int = 2
## What the bonus counts (cards in the sequence, sleeping or charmed enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Block added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var total: int = amount + bonus_amount * c.count(bonus_per)
	for t: Combatant in c.resolve_targets(target):
		c.gain_block(t, total)


func describe() -> String:
	return "Gain %d block%s%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount), EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
