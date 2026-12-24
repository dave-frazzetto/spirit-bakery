class_name ShiftResult
extends RefCounted
## Outcome of one night shift (PRD pastry-time-timing-bar): the zone each plan slot's timing bar landed on. The Pastry
## Time scene fills [member zones] and [member plan] and stores it in [code]GameState.last_shift_result[/code];
## [NightShift] fills [member lines] and [member spoiled] when it applies the result.

var plan: ShiftPlan
## One [enum TimingBarData.Zone] per slot of [member plan], in slot order (a missing entry counts as normal).
var zones: Array[int] = []
## One line per filled recipe slot, in slot order. Filled by NightShift.apply.
var lines: Array[YieldLine] = []
## Ingredient id -> amount that spoiled into the compost bin. Filled by NightShift.apply.
var spoiled: Dictionary[StringName, int] = {}
## True once NightShift.apply changed GameState for this result (guards double application).
var applied: bool = false


func _init(p_plan: ShiftPlan = null, p_zones: Array[int] = []) -> void:
	plan = p_plan if p_plan != null else ShiftPlan.new()
	zones = p_zones.duplicate()


## The zone of slot [param index] (normal when none was recorded).
func zone_of(index: int) -> TimingBarData.Zone:
	if index < 0 or index >= zones.size():
		return TimingBarData.Zone.NORMAL
	return zones[index] as TimingBarData.Zone


## The best zone pressed over the shift for the celebration: Perfect, then Good, else normal (Jinxed never counts).
func best_zone() -> TimingBarData.Zone:
	var best: TimingBarData.Zone = TimingBarData.Zone.NORMAL
	for zone: int in zones:
		if zone == TimingBarData.Zone.PERFECT:
			return TimingBarData.Zone.PERFECT
		if zone == TimingBarData.Zone.GOOD:
			best = TimingBarData.Zone.GOOD
	return best


## Pastries added over all lines, jinxed ones included.
func total_pastries() -> int:
	var total: int = 0
	for line: YieldLine in lines:
		total += line.total()
	return total


## Jinxed pastries added over all lines.
func jinxed_pastries() -> int:
	var total: int = 0
	for line: YieldLine in lines:
		if line.is_jinxed():
			total += line.total()
	return total
