class_name PercentStatus
extends StatusEffect
## A percent debuff per stack on one stat of the owner. Weak (SDD 6 dreams card pool FR-20) and Frail (FR-32) are two
## `.tres` of this one script; [member stat] picks which number it cuts:
## - DAMAGE_DEALT (Weak): the owner's direct hits deal [member percent_per_stack]% less damage per stack (never block,
##   never damage over time), floored at 0. Applied last in the damage order and rounded down (see [DamageCalc]).
## - BLOCK_GAINED (Frail): the owner gains [member percent_per_stack]% less block per stack, rounded down (see
##   [method DamageCalc.block_gain]).

enum Stat { DAMAGE_DEALT, BLOCK_GAINED }

## Which number of the owner this status cuts.
@export var stat: Stat = Stat.DAMAGE_DEALT
@export_range(0, 100) var percent_per_stack: int = 10


func is_debuff() -> bool:
	return true


func damage_factor() -> float:
	return _factor() if stat == Stat.DAMAGE_DEALT else 1.0


func block_factor() -> float:
	return _factor() if stat == Stat.BLOCK_GAINED else 1.0


func describe() -> String:
	if stat == Stat.BLOCK_GAINED:
		return "-%d%% block gained per stack" % percent_per_stack
	return "-%d%% damage per stack" % percent_per_stack


func _factor() -> float:
	return maxf(0.0, 1.0 - percent_per_stack * stacks / 100.0)
