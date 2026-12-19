class_name DamageUpStatus
extends StatusEffect
## Flat bonus to every hit the owner deals, per stack (the Moth's Rally).

@export_range(-99, 999, 1, "or_greater", "or_less") var bonus: int = 2


func flat_damage_bonus() -> int:
	return bonus * stacks


func describe() -> String:
	return "%+d damage" % bonus
