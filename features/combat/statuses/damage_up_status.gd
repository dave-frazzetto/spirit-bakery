class_name DamageUpStatus
extends StatusEffect
## Flat bonus to every damage instance the owner deals (the Moth's Rally, the Host's Swell).

@export_range(-99, 99) var bonus: int = 2
## Re-applying adds the bonus on top (Swell grows every turn) instead of only refreshing the duration.
@export var stacking: bool = false


func modify_outgoing_damage(amount: int) -> int:
	return maxi(0, amount + bonus)


func merge(other: StatusEffect) -> void:
	super.merge(other)
	var more: DamageUpStatus = other as DamageUpStatus
	if stacking and more != null:
		bonus += more.bonus


func describe() -> String:
	return "%+d damage" % bonus
