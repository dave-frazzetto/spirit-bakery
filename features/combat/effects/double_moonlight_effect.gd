class_name DoubleMoonlightEffect
extends CardEffect
## Channel (SDD 6 FR-14): the witch gains as much Moonlight as she has, doubling it (capped by the Moonlight cap when
## one is set). Repeats on every resolution.


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.gain_moonlight(c.moonlight())


func describe() -> String:
	return "Double your Moonlight"
