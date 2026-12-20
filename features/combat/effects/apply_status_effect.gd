class_name ApplyStatusEffect
extends CardEffect
## Applies a status (a StatusEffect resource used as a template; the target gets a runtime copy) with [member stacks]
## stacks. Re-applying the same status adds the stacks. It lasts until the end of the target's turn (SDD 6 FR-7).

@export var status: StatusEffect
## Stacks given per application.
@export_range(1, 99) var stacks: int = 1


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	for t: Combatant in c.resolve_targets(target):
		# A Tempted enemy's debuff on the witch lands at 50%, rounded up, on her and on its second target.
		if status.is_debuff() and c.tempt_splits(t):
			var half: int = CombatEngine.tempted_stacks(stacks, c.source)
			c.apply_status(t, status, half)
			var second: Combatant = c.tempt_target()
			if second != null:
				c.apply_status(second, status, half)
		else:
			c.apply_status(t, status, stacks)


func describe() -> String:
	if status == null:
		return ""
	if not status.shows_stacks:
		return "%s%s" % [status.display_name, EffectText.target_phrase(target)]
	match target:
		Targeting.Rule.SELF:
			return "Gain %d %s" % [stacks, status.display_name]
		Targeting.Rule.ALLY_MOST_DAMAGED, Targeting.Rule.ALLY_ALL, Targeting.Rule.ALLY_FRONT:
			return "Give %d %s%s" % [stacks, status.display_name, EffectText.target_phrase(target)]
	return "Inflict %d %s%s" % [stacks, status.display_name, EffectText.target_phrase(target)]


func uses_target() -> bool:
	return true
