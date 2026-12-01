class_name ShiftResult
extends RefCounted
## Outcome of one night shift (Night Shift SDD 12.5, 14.5). The rhythm scene
## fills grade, final_meter and plan and stores it in
## [code]GameState.last_shift_result[/code]; [NightShift] fills lines and spoiled
## when it applies the result.

## Overall shift grade, read from the final baking meter level.
enum Grade { MISS, GOOD, PERFECT }

var grade: Grade = Grade.MISS
## Baking meter level when the song ended, 0..1.
var final_meter: float = 0.0
var plan: ShiftPlan
## One line per recipe (batches merged), in first-appearance order. Filled by NightShift.apply.
var lines: Array[YieldLine] = []
## Ingredient id -> amount that spoiled into the compost bin. Filled by NightShift.apply.
var spoiled: Dictionary[StringName, int] = {}
## True once NightShift.apply changed GameState for this result (guards double application).
var applied: bool = false


func _init(p_grade: Grade = Grade.MISS, p_final_meter: float = 0.0, p_plan: ShiftPlan = null) -> void:
	grade = p_grade
	final_meter = p_final_meter
	plan = p_plan if p_plan != null else ShiftPlan.new()


## Pastries added over all lines.
func total_pastries() -> int:
	var total: int = 0
	for line: YieldLine in lines:
		total += line.total()
	return total


## Display name of a grade ("Miss", "Good", "Perfect").
static func grade_name(g: Grade) -> String:
	match g:
		Grade.PERFECT:
			return "Perfect"
		Grade.GOOD:
			return "Good"
	return "Miss"
