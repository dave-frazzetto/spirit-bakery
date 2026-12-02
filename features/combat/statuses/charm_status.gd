class_name CharmStatus
extends StatusEffect
## Charmed (PRD dream-deck): on its turns the enemy's targeting flips sides. Its attacks hit the other enemies (itself
## when it is alone) and its support (heal, block, buffs on allies) goes to the witch; effects on itself stay on itself.
## Charm never makes it shield the witch, and the witch's cards still target it like any enemy.


func describe() -> String:
	return "Fights for you: its attacks hit its allies"
