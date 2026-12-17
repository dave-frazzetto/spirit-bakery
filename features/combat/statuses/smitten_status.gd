class_name SmittenStatus
extends StatusEffect
## Smitten: while its owner is charmed, its hits on other enemies deal the stacks more ([method DamageCalc.smitten_bonus]). It
## ends with the owner's turn, like the Charm.


func describe() -> String:
	return "While charmed, hits other enemies that much harder"
