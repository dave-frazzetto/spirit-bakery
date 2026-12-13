class_name CharmStatus
extends StatusEffect
## Charmed (PRD dream-deck): on its next turn the enemy only retargets its attacks: they hit the other enemies (itself when
## it is alone). Its support (heal, block, buffs) stays on itself and cards it would add to the witch's deck scatter.
## Charm never makes it shield the witch, and the witch's cards still target it like any enemy.


func describe() -> String:
	return "Fights for you: its attacks hit its allies"
