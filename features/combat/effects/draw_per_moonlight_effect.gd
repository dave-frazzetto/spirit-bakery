class_name DrawPerMoonlightEffect
extends CardEffect
## Dreamweaver (PRD moonlight-currency): the witch draws 1 card per [member per] Moonlight her spend gate SPENT on this
## resolution (rounded down). Put it after a `spend_moonlight(all=yes)` gate; without a payment it draws nothing. Bounded
## only by the piles; repeats on every resolution (FR-14).

## Moonlight spent per card drawn.
@export_range(1, 9) var per: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.draw(floori(c.spent / float(per)))


func describe() -> String:
	return "Draw 1 card per %d Moonlight spent" % per if per > 1 else "Draw 1 card per Moonlight spent"


func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	var cards: int = floori(int(info.get("spent", 0)) / float(per))
	if cards > 0:
		return "Draw %d card%s" % [cards, "" if cards == 1 else "s"]
	return describe_paid(inherited, prior)
