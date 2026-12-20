class_name MultiplyStatusEffect
extends CardEffect
## Multiplies the stacks of [member status] on each target ("Double the enemy's Poison", PRD nightmare-build): it adds
## stacks x ([member factor] - 1), at most [member max_added] per resolution, so a lit card replayed again and again
## grows it a bounded amount each time. A target without the status gets nothing.

@export var status: StatusEffect
## What the stacks are multiplied by (2 = double).
@export_range(2, 9) var factor: int = 2
## Most stacks added per target on one resolution. 0 = no limit.
@export_range(0, 99) var max_added: int = 10


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	for t: Combatant in c.resolve_targets(target):
		var have: StatusEffect = t.find_status(status.id)
		if have == null or have.stacks <= 0:
			continue
		var added: int = have.stacks * (factor - 1)
		if max_added > 0:
			added = mini(added, max_added)
		c.apply_status(t, status, added)


func describe() -> String:
	if status == null:
		return ""
	var text: String = "Double the enemy's %s" % status.display_name if factor == 2 \
			else "Multiply the enemy's %s by %d" % [status.display_name, factor]
	text += EffectText.target_phrase(target)
	if max_added > 0:
		text += " (max +%d)" % max_added
	return text


func uses_target() -> bool:
	return true
