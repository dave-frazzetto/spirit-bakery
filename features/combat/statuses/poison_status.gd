class_name PoisonStatus
extends StatusEffect
## Poison (SDD 6 dreams card pool FR-32, PRD nightmare-build): the owner loses health equal to its stacks, ignoring block
## (not a hit: no Frail, Moonlight, attack bonus or shields; see [method CombatEngine._tick_status_damage]): the witch at
## the end of her turn, an enemy at the start of its turn, before it acts, so lethal Poison stops the attack. Then it
## expires like every status, so it is re-applied each turn.


func is_debuff() -> bool:
	return true


func end_of_turn_damage() -> int:
	return stacks


func describe() -> String:
	return "Loses that much health, ignoring block and Shield: an enemy when its turn starts, you at the end of yours"
