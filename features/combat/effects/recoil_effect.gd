class_name RecoilEffect
extends CardEffect
## The witch gains Recoil ([RecoilStatus]): until her next turn, an enemy whose hit is stopped by her block or shield takes
## that much damage.

const STATUS: StatusEffect = preload("res://data/statuses/recoil.tres")

## Recoil gained.
@export_range(0, 999, 1, "or_greater") var amount: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		c.apply_status(t, STATUS, c.number_of(self, amount) + c.bonus_of(self))


func describe() -> String:
	return "Gain %d Recoil" % amount


func live_text(info: Dictionary) -> String:
	return _with_timing("Gain %d Recoil" % number_for(amount, info), info)


func instead_phrase() -> String:
	return "gain %d instead" % instead


func paid_bonus_phrase() -> String:
	return "+%d Recoil" % paid_bonus if paid_bonus > 0 else ""


func uses_target() -> bool:
	return true


## Recoil is part of a defense: a card that gives it is a defense card.
func protects(inherited: Targeting.Rule) -> bool:
	return _aims_at_own_side(inherited)
