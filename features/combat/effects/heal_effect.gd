class_name HealEffect
extends CardEffect
## Restore health, never above the target's maximum.

@export_range(0, 999, 1, "or_greater") var amount: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.heal(t, amount)


func describe() -> String:
	return "Heal %d%s" % [amount, EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
