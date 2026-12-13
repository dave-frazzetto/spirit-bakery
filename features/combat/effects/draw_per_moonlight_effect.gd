class_name DrawPerMoonlightEffect
extends CardEffect
## Dreamweaver (SDD 6): the witch draws 1 card per [member per] Moonlight she has (rounded down). Bounded only by the
## piles; repeats on every resolution (FR-14).

## Moonlight needed per card drawn.
@export_range(1, 9) var per: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.draw(floori(c.moonlight() / float(per)))


func describe() -> String:
	return "Draw 1 card per %d Moonlight" % per if per > 1 else "Draw 1 card per Moonlight"
