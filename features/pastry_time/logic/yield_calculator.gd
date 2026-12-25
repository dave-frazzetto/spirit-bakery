class_name YieldCalculator
extends RefCounted
## Pastries per plan slot for a finished shift (SDD 14, "Results per slot"): one line per filled recipe slot with the
## slot's pastry count, baked or jinxed. Bakery upgrades add [param extra_per_slot] pastries to every slot
## ([member YieldLine.upgrade_bonus]); in a jinxed slot the whole line is jinxed, those included.


## [param jinxed] has one entry per slot of [param plan] (a missing entry counts as baked).
static func calculate(plan: ShiftPlan, jinxed: Array[bool], extra_per_slot: int = 0) -> Array[YieldLine]:
	var lines: Array[YieldLine] = []
	if plan == null:
		return lines
	for i: int in plan.slots.size():
		var slot: PlanSlot = plan.slots[i]
		if slot == null or slot.is_empty():
			continue
		var line := YieldLine.new(slot.recipe, slot.count, i < jinxed.size() and jinxed[i])
		line.upgrade_bonus = maxi(extra_per_slot, 0)
		lines.append(line)
	return lines
