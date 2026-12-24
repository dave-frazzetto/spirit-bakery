class_name ShiftGrading
extends RefCounted
## Shift grade from the final baking meter level (Night Shift SDD 12.5).

## Tolerance so a meter that lands on a threshold through float steps (0.04 * n) counts.
const EPSILON: float = 0.000001


## PERFECT from perfect_threshold, GOOD from good_threshold, MISS below.
static func grade_for(meter: float, balance: RhythmBalance) -> ShiftResult.Grade:
	if meter + EPSILON >= balance.perfect_threshold:
		return ShiftResult.Grade.PERFECT
	if meter + EPSILON >= balance.good_threshold:
		return ShiftResult.Grade.GOOD
	return ShiftResult.Grade.MISS


## Bonus fraction of the planned pastries for [param grade] (0 on MISS).
static func bonus_for(grade: ShiftResult.Grade, balance: RhythmBalance) -> float:
	match grade:
		ShiftResult.Grade.PERFECT:
			return balance.perfect_bonus
		ShiftResult.Grade.GOOD:
			return balance.good_bonus
	return 0.0
