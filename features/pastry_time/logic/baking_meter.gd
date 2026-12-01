class_name BakingMeter
extends RefCounted
## The baking meter (Night Shift SDD 12.5b): starts empty, fills on every hit,
## drops on every miss, clamped to [0, 1]. Its level when the song ends sets the grade.

## Emitted whenever the level changes (including reset).
signal changed(level: float)

var level: float = 0.0
var _balance: RhythmBalance


func _init(balance: RhythmBalance = null) -> void:
	_balance = balance if balance != null else RhythmBalance.new()


func hit() -> void:
	_set_level(level + _balance.meter_fill_per_hit)


func miss() -> void:
	_set_level(level - _balance.meter_drop_per_miss)


func reset() -> void:
	_set_level(0.0)


## The grade the current level would give.
func grade() -> ShiftResult.Grade:
	return ShiftGrading.grade_for(level, _balance)


## True from the fire threshold up (strong glow and fire VFX).
func is_on_fire() -> bool:
	return level + ShiftGrading.EPSILON >= _balance.fire_threshold


func _set_level(value: float) -> void:
	level = clampf(value, 0.0, 1.0)
	changed.emit(level)
