class_name DrawEffect
extends CardEffect
## Draw cards (witch only). Reshuffles the discard pile when the draw pile runs dry; draws fewer when both
## are empty. No per-turn limit (SDD 6 FR-6). A spend gate that paid adds [member CardEffect.paid_bonus] cards.

@export_range(1, 10) var count: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.draw(count + c.bonus_of(self))


func describe() -> String:
	return "Draw %d card%s" % [count, "" if count == 1 else "s"]


func paid_bonus_phrase() -> String:
	return "draw %d more" % paid_bonus if paid_bonus > 0 else ""
