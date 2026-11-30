class_name DamageUpStatus
extends StatusEffect
## Flat bonus to every damage instance the owner deals (the Moth's Rally).

@export_range(-99, 99) var bonus: int = 2


func modify_outgoing_damage(amount: int) -> int:
	return maxi(0, amount + bonus)


func describe() -> String:
	return "%+d damage" % bonus
