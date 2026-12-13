class_name DrawEffect
extends CardEffect
## Draw cards (witch only). Reshuffles the discard pile when the draw pile runs dry; draws fewer when both
## are empty. No per-turn limit (SDD 6 FR-6).

@export_range(1, 10) var count: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	EffectText.cast(ctx).draw(count)


func describe() -> String:
	return "Draw %d card%s" % [count, "" if count == 1 else "s"]
