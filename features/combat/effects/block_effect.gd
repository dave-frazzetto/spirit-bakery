class_name BlockEffect
extends CardEffect
## Gain block (absorbs damage, wears off at the start of its owner's turn). An optional counter adds
## [member bonus_amount] per counted thing; a spend gate that paid adds [member CardEffect.paid_bonus] to the same gain
## (one gain, one Frail cut). Moonlight adds nothing by itself.

@export_range(0, 999, 1, "or_greater") var amount: int = 2
## What the bonus counts (cards in the sequence, sleeping or tempted enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Block added per counted thing.
@export_range(0, 999, 1, "or_greater") var bonus_amount: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.tempted:
		c.fail("Tempted: no block")
		return
	var total: int = c.number_of(self, amount) + bonus_amount * c.count(bonus_per) + c.bonus_of(self)
	for t: Combatant in c.resolve_targets(target):
		c.gain_block(t, total)


func describe() -> String:
	return "Gain %d block%s%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount), EffectText.target_phrase(target)]


func instead_phrase() -> String:
	return "gain %d instead" % instead


func paid_bonus_phrase() -> String:
	return "+%d block" % paid_bonus if paid_bonus > 0 else ""


## The live numbers of this effect for [param info]: the block the witch gets now ([code]value[/code]: base plus counter
## bonus, then Frail, as [method DamageCalc.block_gain]) and the pieces of the formula.
func _live(info: Dictionary) -> Dictionary:
	var base: int = number_for(amount, info) + bonus_amount * DamageEffect._info_count(bonus_per, info)
	var factor: float = float(info.get("block_factor", 1.0))
	var gained: int = floori(base * factor + 1e-6) if factor < 1.0 else base
	return {"base": base, "factor": factor, "value": maxi(0, gained)}


func live_text(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	return _with_timing("Gain %d block%s" % [live.value, EffectText.target_phrase(target)], info)


func live_formula(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	if float(live.factor) >= 1.0:
		return ""
	return "(%d) x %d%% Frail = %d" % [live.base, roundi(float(live.factor) * 100.0), live.value]


func uses_target() -> bool:
	return true


func protects(inherited: Targeting.Rule) -> bool:
	return _aims_at_own_side(inherited)


func strengthened(_damage_percent: int, block_percent: int) -> CardEffect:
	var copy: BlockEffect = duplicate() as BlockEffect
	copy.amount = CardEffect.scaled(amount, block_percent)
	copy.instead = CardEffect.scaled(instead, block_percent)
	copy.bonus_amount = CardEffect.scaled(bonus_amount, block_percent)
	return copy
