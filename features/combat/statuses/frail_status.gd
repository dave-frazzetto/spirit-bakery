class_name FrailStatus
extends StatusEffect
## Frail (ADR frail-cuts-damage-and-block-together-weak-is-merged-into-it): a percent debuff per stack on BOTH numbers of
## the owner. Its direct hits deal [member percent_per_stack]% less damage per stack (never damage over time), applied last
## in the damage order and rounded down (see [DamageCalc]); and it gains [member percent_per_stack]% less block per stack,
## rounded down (see [method DamageCalc.block_gain]). Both floors at 0. Until the end of the owner's turn, like any status.

@export_range(0, 100) var percent_per_stack: int = 10


func is_debuff() -> bool:
	return true


func damage_factor() -> float:
	return _factor()


func block_factor() -> float:
	return _factor()


func describe() -> String:
	return "-%d%% damage and block per stack" % percent_per_stack


func _factor() -> float:
	return maxf(0.0, 1.0 - percent_per_stack * stacks / 100.0)
