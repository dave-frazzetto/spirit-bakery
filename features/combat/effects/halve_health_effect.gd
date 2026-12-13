class_name HalveHealthEffect
extends CardEffect
## Eclipse (SDD 6 FR-21): spend [member moonlight_cost] Moonlight to halve the target's current HP (it keeps the
## rounded-up half). The loss ignores block and shields and gets no Moonlight bonus; death and phase two still happen
## (bosses can be halved in any phase). With too little Moonlight it fizzles and nothing is spent.

## Moonlight paid once before the halving.
@export_range(0, 99) var moonlight_cost: int = 3


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.moonlight() < moonlight_cost or not c.spend_moonlight(moonlight_cost):
		c.fail("Not enough Moonlight")
		return
	for t: Combatant in c.resolve_targets(target):
		if c.engine.outcome != CombatEngine.Outcome.ONGOING:
			return
		c.lose_health(t, floori(t.health / 2.0))


func describe() -> String:
	var text: String = "halve the enemy's current HP" if _single_enemy() else "halve the current HP%s" % EffectText.target_phrase(target)
	if moonlight_cost <= 0:
		return text.substr(0, 1).to_upper() + text.substr(1)
	return "Spend %d Moonlight: %s" % [moonlight_cost, text]


func _single_enemy() -> bool:
	return target in [Targeting.Rule.INHERIT, Targeting.Rule.OPPONENT_FRONT, Targeting.Rule.OPPONENT_SECOND, Targeting.Rule.OPPONENT_BACK]


func uses_target() -> bool:
	return true
