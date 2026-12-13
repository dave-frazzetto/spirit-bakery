class_name MirrorIntentEffect
extends CardEffect
## Turned against itself: deal the target's own intended attack damage to it (what its next action would deal,
## its buffs included). Nothing when it does not mean to attack.

## Damage added on top of the mirrored intent.
@export_range(0, 99) var extra: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		var intended: int = 0
		var action: EnemyActionData = t.next_action()
		if action != null:
			for effect: CardEffect in action.effects:
				var dmg: DamageEffect = effect as DamageEffect
				if dmg != null:
					intended += DamageCalc.outgoing(t, dmg.amount)
		if intended + extra > 0:
			c.deal_damage(t, intended + extra)


func describe() -> String:
	return "Deal the target's intended attack damage%s to it%s" % [" +%d" % extra if extra > 0 else "", EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
