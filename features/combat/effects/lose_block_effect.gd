class_name LoseBlockEffect
extends CardEffect
## The witch loses all of her block (Pillow Avalanche throws it). Put it after the effect that counts the block.


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.lose_block(c.source)


func describe() -> String:
	return "Lose all your block"


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return _with_condition(_lower_first(describe()))


## A drawback, not a utility effect: it never adds a purple half to the card ([method CardKindPalette.role_of]).
func is_utility(_inherited: Targeting.Rule) -> bool:
	return false
