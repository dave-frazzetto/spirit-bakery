class_name ShiftResult
extends RefCounted
## Outcome of one night shift (SDD 14): each plan slot was baked or jinxed. The Pastry Time scene fills [member jinxed]
## and [member plan] and stores it in [code]GameState.last_shift_result[/code]; [NightShift] fills [member lines] and
## [member spoiled] when it applies the result.

var plan: ShiftPlan
## One entry per slot of [member plan], in slot order: true = jinxed (a missing entry counts as baked).
var jinxed: Array[bool] = []
## One line per filled recipe slot, in slot order. Filled by NightShift.apply.
var lines: Array[YieldLine] = []
## Ingredient id -> amount that spoiled into the compost bin. Filled by NightShift.apply.
var spoiled: Dictionary[StringName, int] = {}
## True once NightShift.apply changed GameState for this result (guards double application).
var applied: bool = false


func _init(p_plan: ShiftPlan = null, p_jinxed: Array[bool] = []) -> void:
	plan = p_plan if p_plan != null else ShiftPlan.new()
	jinxed = p_jinxed.duplicate()


## True when slot [param index] was jinxed.
func slot_jinxed(index: int) -> bool:
	return index >= 0 and index < jinxed.size() and jinxed[index]


## True when at least one slot was jinxed (no celebration).
func any_jinxed() -> bool:
	return jinxed.has(true)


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
