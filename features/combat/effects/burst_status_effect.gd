class_name BurstStatusEffect
extends CardEffect
## Bursts [member status] on each target now (Restless Night, PRD nightmare-build): the target loses its stacks x
## [member factor] in health at once, ignoring block and Shield (not a hit, like the Poison tick), and the status ends.
## A target without the status loses nothing.

@export var status: StatusEffect
## Health lost per stack.
@export_range(1, 9) var factor: int = 2


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	for t: Combatant in c.resolve_targets(target):
		var have: StatusEffect = t.find_status(status.id)
		if have == null or have.stacks <= 0:
			continue
		var amount: int = have.stacks * factor
		c.remove_status(t, have)
		c.lose_health(t, amount, have)


func describe() -> String:
	if status == null:
		return ""
	var lost: String = "its %s" % status.display_name if factor == 1 else "%s its %s" % [_times_word(), status.display_name]
	return "The enemy loses %s now, then its %s ends" % [lost, status.display_name]


func _times_word() -> String:
	match factor:
		2:
			return "twice"
		3:
			return "three times"
	return "%d times" % factor


func uses_target() -> bool:
	return true
