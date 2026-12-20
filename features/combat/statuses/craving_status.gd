class_name CravingStatus
extends StatusEffect
## Craving: while its owner is Tempted, its hits on itself or the other enemies deal the stacks more, never its hits on the
## witch ([method DamageCalc.craving_bonus]). It ends with the owner's turn, like Tempted.


func describe() -> String:
	return "While Tempted, deals that much more damage to itself or other enemies"
