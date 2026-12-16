class_name BlockEffect
extends CardEffect
## Gain block (absorbs damage, wears off at the start of its owner's turn). An optional counter adds
## [member bonus_amount] per counted thing.

@export_range(0, 99) var amount: int = 2
## What the bonus counts (cards in the sequence, sleeping or charmed enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Block added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var total: int = amount + bonus_amount * c.count(bonus_per)
	for t: Combatant in c.resolve_targets(target):
		c.gain_block(t, total)


func describe() -> String:
	return "Gain %d block%s%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount), EffectText.target_phrase(target)]


## The live numbers of this effect for [param info]: the block the witch gets now ([code]value[/code]: base plus counter
## bonus plus her Moonlight, then Frail, as [method DamageCalc.block_gain]) and the pieces of the formula.
func _live(info: Dictionary) -> Dictionary:
	var moonlight: int = int(info.get("moonlight", 0))
	var base: int = amount + bonus_amount * DamageEffect._info_count(bonus_per, info)
	var factor: float = float(info.get("block_factor", 1.0))
	var added: int = moonlight if base > 0 else 0
	var raw: int = base + added
	var value: int = floori(raw * factor + 1e-6) if factor < 1.0 else raw
	return {"base": base, "moonlight": added, "factor": factor, "raw": raw, "value": maxi(0, value)}


func live_text(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	return _with_timing("Gain %d block%s" % [live.value, EffectText.target_phrase(target)])


func live_formula(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	if int(live.moonlight) == 0 and float(live.factor) >= 1.0:
		return ""
	var text: String = str(live.base)
	if int(live.moonlight) > 0:
		text += " + %d Moonlight" % live.moonlight
	if float(live.factor) < 1.0:
		text = "(%s) x %d%% Frail" % [text, roundi(float(live.factor) * 100.0)]
	return "%s = %d" % [text, live.value]


func uses_target() -> bool:
	return true
