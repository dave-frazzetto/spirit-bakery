class_name WeakStatus
extends StatusEffect
## Weak (SDD 6 dreams card pool FR-20): the owner's direct hits deal [member percent_per_stack]% less damage per stack
## (never block, never damage over time), floored at 0. Applied last in the damage order and rounded down
## (see [DamageCalc]).

@export_range(0, 100) var percent_per_stack: int = 10


func damage_factor() -> float:
	return maxf(0.0, 1.0 - percent_per_stack * stacks / 100.0)


func describe() -> String:
	return "-%d%% damage per stack" % percent_per_stack
