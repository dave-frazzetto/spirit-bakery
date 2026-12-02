class_name WakeEffect
extends CardEffect
## Wakes sleeping targets without hurting them (an alarm). Default: every ally of the source.


func _init() -> void:
	target = Targeting.Rule.ALLY_ALL


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.wake(t)


func describe() -> String:
	return "Wake%s" % (" all allies" if target == Targeting.Rule.ALLY_ALL else EffectText.target_phrase(target))


func uses_target() -> bool:
	return true
