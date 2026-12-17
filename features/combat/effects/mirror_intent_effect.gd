class_name MirrorIntentEffect
extends CardEffect
## Turned against itself: deal the target's own intended attack damage to it (what its next action would deal,
## its buffs included). Nothing when it does not mean to attack.

## Damage added on top of the mirrored intent.
@export_range(0, 99) var extra: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		var intended: int = c.engine.intended_attack(t)
		if intended + extra > 0:
			c.deal_damage(t, intended + extra)


func worth_paying(ctx: Object) -> bool:
	var c: EffectContext = EffectText.cast(ctx)
	return c.resolve_targets(target).any(func(t: Combatant) -> bool: return c.engine.intended_attack(t) + extra > 0)


func describe() -> String:
	return "Deal the enemy's own attack%s to it" % (" +%d" % extra if extra > 0 else "")


func uses_target() -> bool:
	return true
