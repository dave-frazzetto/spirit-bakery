class_name StripShieldEffect
extends CardEffect
## Removes [member count] shield charges from the enemy (the aimed one; every enemy for a Sweep card). Not a hit: it
## deals no damage and wakes nobody. Each charge removed records SHIELD_CHANGED "spent", like a hit that popped one
## (Starlight Needle: "Spend 2: remove 2 shield charges first", so the hit that follows lands).

## Shield charges removed from each target.
@export_range(1, 9) var count: int = 1


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.strip_shield(t, count)


func describe() -> String:
	return "Remove %d shield charge%s%s" % [count, "" if count == 1 else "s", EffectText.target_phrase(target)]


func describe_paid(inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return "Remove %d shield charge%s first%s" % [count, "" if count == 1 else "s", EffectText.target_phrase(_text_rule(inherited))]


func _text_rule(inherited: Targeting.Rule) -> Targeting.Rule:
	return inherited if target == Targeting.Rule.INHERIT else target


func uses_target() -> bool:
	return true
