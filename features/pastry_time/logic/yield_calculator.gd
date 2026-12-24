class_name YieldCalculator
extends RefCounted
## Pastries per recipe for a finished shift (PRD bake-plan-slots: one line per filled recipe slot). Per slot:
## base = its pastry count; bonus = 0 on MISS, otherwise max(1, roundi(count * bonus fraction)). Bakery upgrades add
## [param extra_per_slot] pastries to every slot ([member YieldLine.upgrade_bonus], not scaled by the grade).
## A bridge until Pastry Time's per-slot timing bars score each slot on its own: one grade for the whole plan.


static func calculate(plan: ShiftPlan, grade: ShiftResult.Grade, balance: RhythmBalance,
		extra_per_slot: int = 0) -> Array[YieldLine]:
	var lines: Array[YieldLine] = []
	if plan == null:
		return lines
	var pct: float = ShiftGrading.bonus_for(grade, balance)
	for slot: PlanSlot in plan.slots:
		if slot == null or slot.is_empty():
			continue
		var line := YieldLine.new(slot.recipe, slot.count, slot_bonus(slot.count, grade, pct))
		line.upgrade_bonus = maxi(extra_per_slot, 0)
		lines.append(line)
	return lines


## Bonus pastries for a slot of [param count] pastries at [param pct].
static func slot_bonus(count: int, grade: ShiftResult.Grade, pct: float) -> int:
	if grade == ShiftResult.Grade.MISS or count <= 0:
		return 0
	return maxi(1, roundi(count * pct))
