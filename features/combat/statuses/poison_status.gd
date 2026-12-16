class_name PoisonStatus
extends StatusEffect
## Poison (SDD 6 dreams card pool FR-32, the Damage over time archetype): at the end of its owner's turn the owner loses
## health equal to its stacks, ignoring block (not a hit: no Weak, Moonlight, attack bonus or shields; see
## [method CombatEngine._tick_end_of_turn]). Then it expires like every status, so the DoT enemy re-applies it.


func is_debuff() -> bool:
	return true


func end_of_turn_damage() -> int:
	return stacks


func describe() -> String:
	return "Loses health equal to its stacks at the end of its turn, ignoring block"
