class_name ApplyStatusEffect
extends CardEffect
## Applies a status (a StatusEffect resource used as a template; the target gets a runtime copy).
## Re-applying the same status refreshes its duration instead of stacking.

@export var status: StatusEffect


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	for t: Combatant in c.resolve_targets(target):
		c.apply_status(t, status)


func describe() -> String:
	if status == null:
		return ""
	return "%s (%s) for %d turn%s%s" % [status.display_name, status.describe(), status.duration, "" if status.duration == 1 else "s", EffectText.target_phrase(target)]
