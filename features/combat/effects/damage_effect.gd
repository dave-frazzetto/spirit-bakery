class_name DamageEffect
extends CardEffect
## Deal damage, optionally spending Sugar for a bonus (SDD 11.1).
##
## Sugar is spent ONCE per resolution, before the first hit; the bonus applies to every target.
## Optional Sugar (default): with too little Sugar only the bonus shrinks, the damage still happens.
## Required Sugar: without enough Sugar the whole effect fails and nothing is dealt.

enum SugarSpend {
	NONE, ## No Sugar involved.
	AMOUNT, ## Spend up to [member sugar_amount] Sugar.
	ALL, ## Spend all Sugar.
}

## Base damage.
@export_range(0, 99) var amount: int = 2
## Whether and how much Sugar this effect spends.
@export var sugar_spend: SugarSpend = SugarSpend.NONE
## Sugar to spend when [member sugar_spend] is AMOUNT.
@export_range(1, 99) var sugar_amount: int = 1
## Extra damage per Sugar actually spent.
@export_range(0, 99) var bonus_per_sugar: int = 0
## Required: with less Sugar than needed (at least 1 for ALL) the whole effect fails.
@export var sugar_required: bool = false


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var targets: Array[Combatant] = c.resolve_targets(target)
	if targets.is_empty():
		return
	var bonus: int = 0
	if sugar_spend != SugarSpend.NONE:
		var wanted: int = c.source.sugar if sugar_spend == SugarSpend.ALL else sugar_amount
		if sugar_required and (c.source.sugar < wanted or c.source.sugar <= 0):
			c.fail("Needs Sugar")
			return
		bonus = c.spend_sugar(wanted) * bonus_per_sugar
	for t: Combatant in targets:
		if c.engine.outcome != CombatEngine.Outcome.ONGOING:
			return
		c.deal_damage(t, amount + bonus)


func describe() -> String:
	var text: String = "Deal %d damage%s" % [amount, EffectText.target_phrase(target)]
	match sugar_spend:
		SugarSpend.AMOUNT:
			text += "; %sspend %d Sugar for +%d" % ["must " if sugar_required else "", sugar_amount, bonus_per_sugar]
		SugarSpend.ALL:
			text += "; %sspend all Sugar for +%d each" % ["must " if sugar_required else "", bonus_per_sugar]
	return text
