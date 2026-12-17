class_name CharmEffect
extends CardEffect
## Charms the target ([CharmStatus]): its next action hits another enemy. With [member others] it charms every enemy except
## the aimed one (Serenade). An enemy that is charmed already stays as it is, and a spend gate whose Charm would change
## nothing does not pay.

const STATUS: StatusEffect = preload("res://data/statuses/charm.tres")

## Every enemy except the aimed one, instead of the target.
@export var others: bool = false


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in _targets(c):
		if not t.is_charmed():
			c.apply_status(t, STATUS)


func worth_paying(ctx: Object) -> bool:
	return _targets(EffectText.cast(ctx)).any(func(t: Combatant) -> bool: return not t.is_charmed() and not t.is_immune(STATUS.id))


func _targets(c: EffectContext) -> Array[Combatant]:
	var aimed: Array[Combatant] = c.resolve_targets(target)
	if not others:
		return aimed
	return c.engine.opponents_of(c.source).filter(func(t: Combatant) -> bool: return not aimed.has(t))


func describe() -> String:
	return describe_for(Targeting.Rule.INHERIT)


func describe_for(inherited: Targeting.Rule) -> String:
	if others:
		return "Charm every other enemy"
	var rule: Targeting.Rule = inherited if target == Targeting.Rule.INHERIT else target
	return "Charm every enemy" if rule == Targeting.Rule.OPPONENT_ALL else "Charm the enemy"


func uses_target() -> bool:
	return true
