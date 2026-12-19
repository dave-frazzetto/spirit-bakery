class_name GainAttackBonusEffect
extends CardEffect
## Swell (SDD 6 dreams card pool FR-8): a permanent attack bonus trait (not a status): every hit the target deals for
## the rest of the fight gets +[member amount] flat damage, and gaining it again adds up.

## Flat damage added to every hit, per gain.
@export_range(1, 999, 1, "or_greater") var amount: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.gain_attack_bonus(t, amount)


func describe() -> String:
	return "Swell: +%d attack for the rest of the fight%s" % [amount, EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
