class_name GainShieldEffect
extends CardEffect
## Shield charges (SDD 6 dreams card pool FR-32, the Shielded archetype): the target gains [member amount] charges (plus the
## spend gate's [member CardEffect.paid_bonus] when it paid), never taking its charges above [member cap] when that is set.
## Each hit on it spends one charge and deals 0, whatever its size; a Sweep is one hit per enemy; charges persist
## across turns; Eclipse's halving and Poison ignore them.

## Shield charges gained per application.
@export_range(1, 99) var amount: int = 1
## Most charges the target may hold after the gain (Cuddle Up: 3). 0 = unlimited.
@export_range(0, 99) var cap: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var gained: int = amount + c.bonus_of(self)
	for t: Combatant in c.resolve_targets(target):
		var room: int = gained if cap <= 0 else mini(gained, cap - t.shield_charges)
		c.gain_shield(t, room)


func describe() -> String:
	var text: String
	match target:
		Targeting.Rule.SELF, Targeting.Rule.INHERIT:
			text = "Gain %d Shield" % amount
		_:
			text = "Give %d Shield%s" % [amount, EffectText.target_phrase(target)]
	if cap > 0:
		text += " (max %d)" % cap
	return text


func paid_bonus_phrase() -> String:
	return "+%d Shield" % paid_bonus if paid_bonus > 0 else ""


func uses_target() -> bool:
	return true


func protects(inherited: Targeting.Rule) -> bool:
	return _aims_at_own_side(inherited)
