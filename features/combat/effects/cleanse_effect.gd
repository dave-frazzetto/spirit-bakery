class_name CleanseEffect
extends CardEffect
## Removes every debuff of the witch (Weak, Frail, Poison and any status marked [member StatusEffect.debuff]): one
## STATUS_EXPIRED each. Her Moonlight and other buffs stay (Lavender Tea: "Spend 2: ..., remove your debuffs").


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.cleanse(t)


func describe() -> String:
	return "Remove your debuffs"


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return "remove your debuffs"
