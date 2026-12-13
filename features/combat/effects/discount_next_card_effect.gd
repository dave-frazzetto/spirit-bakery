class_name DiscountNextCardEffect
extends CardEffect
## Moonrise (SDD 6 FR-19): the next card played costs [member amount] less (never below 0). Happens on the card's first
## resolution only (FR-14: replays do not set it again), sets the discount rather than adding to it (no stacking); the
## next play uses it up, a sacrifice does not, and it is lost at the end of the turn.

## Mana off the next card played.
@export_range(1, 9) var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.replay:
		return
	c.set_cost_discount(amount)


func describe() -> String:
	return "The next card played costs %d less" % amount
