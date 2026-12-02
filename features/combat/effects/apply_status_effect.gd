class_name ApplyStatusEffect
extends CardEffect
## Applies a status (a StatusEffect resource used as a template; the target gets a runtime copy).
## Re-applying the same status refreshes its duration instead of stacking (unless the status stacks).

@export var status: StatusEffect
## Turns it lasts (0 = the status template's own duration).
@export_range(0, 99) var duration: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	for t: Combatant in c.resolve_targets(target):
		c.apply_status(t, status, duration)


func describe() -> String:
	if status == null:
		return ""
	var turns: int = duration if duration > 0 else status.duration
	if status.duration >= 99 and duration == 0:
		return "%s (%s)%s" % [status.display_name, status.describe(), EffectText.target_phrase(target)]
	return "%s %d%s" % [status.display_name, turns, EffectText.target_phrase(target)] if status is SleepStatus or status is CharmStatus \
		else "%s (%s) for %d turn%s%s" % [status.display_name, status.describe(), turns, "" if turns == 1 else "s", EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
