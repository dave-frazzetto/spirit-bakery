class_name YieldCalculator
extends RefCounted
## Pastries per plan slot for a finished shift (PRD pastry-time-timing-bar): one line per filled recipe slot, scored by
## the zone its own timing bar landed on. Per slot: base = its pastry count; bonus = max(1, round(count * bonus
## fraction)) on Good or Perfect, 0 on normal and Jinxed. Bakery upgrades add [param extra_per_slot] pastries to every
## slot ([member YieldLine.upgrade_bonus], not scaled by the zone); on Jinxed the whole line is jinxed, those included.


static func calculate(plan: ShiftPlan, zones: Array[int], settings: PastryTimeSettings,
		extra_per_slot: int = 0) -> Array[YieldLine]:
	var lines: Array[YieldLine] = []
	if plan == null:
		return lines
	for i: int in plan.slots.size():
		var slot: PlanSlot = plan.slots[i]
		if slot == null or slot.is_empty():
			continue
		var zone: TimingBarData.Zone = (zones[i] if i < zones.size() else TimingBarData.Zone.NORMAL) as TimingBarData.Zone
		var line := YieldLine.new(slot.recipe, slot.count, slot_bonus(slot.count, zone, settings), zone)
		line.upgrade_bonus = maxi(extra_per_slot, 0)
		lines.append(line)
	return lines


## Bonus pastries for a slot of [param count] pastries whose bar landed on [param zone].
static func slot_bonus(count: int, zone: TimingBarData.Zone, settings: PastryTimeSettings) -> int:
	var pct: float = settings.bonus_for(zone) if settings != null else 0.0
	if pct <= 0.0 or count <= 0:
		return 0
	return maxi(1, roundi(count * pct))
