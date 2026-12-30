class_name TemptEffect
extends CardEffect
## Tempts the target ([TemptStatus]): its next action also hits a second target, at half. With [member others] it tempts every
## enemy except the aimed one (Serenade). An enemy that is Tempted already stays as it is, and a spend gate whose Tempt would change
## nothing does not pay.

const STATUS: StatusEffect = preload("res://data/statuses/tempted.tres")

## Every enemy except the aimed one, instead of the target.
@export var others: bool = false


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in _targets(c):
		if not t.is_tempted():
			c.apply_status(t, STATUS)


func _targets(c: EffectContext) -> Array[Combatant]:
	var aimed: Array[Combatant] = c.resolve_targets(target)
	if not others:
		return aimed
	return c.engine.opponents_of(c.source).filter(func(t: Combatant) -> bool: return not aimed.has(t))


func describe() -> String:
	return describe_for(Targeting.Rule.INHERIT)


func describe_for(inherited: Targeting.Rule) -> String:
	if others:
		return "Tempt every other enemy"
	var rule: Targeting.Rule = inherited if target == Targeting.Rule.INHERIT else target
	return "Tempt every enemy" if rule == Targeting.Rule.OPPONENT_ALL else "Tempt the enemy"


func uses_target() -> bool:
	return true
