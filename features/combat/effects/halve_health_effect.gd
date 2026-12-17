class_name HalveHealthEffect
extends CardEffect
## Eclipse (SDD 6 FR-21): halves the target's current HP (it keeps the rounded-up half). The loss ignores block and
## shields and gets no bonus; death and phase two still happen (bosses can be halved in any phase). The Moonlight price is
## the card's spend gate ([SpendMoonlightEffect], Spend 5) with this effect marked [member CardEffect.if_paid].


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	for t: Combatant in c.resolve_targets(target):
		if c.engine.outcome != CombatEngine.Outcome.ONGOING:
			return
		c.lose_health(t, floori(t.health / 2.0))


func describe() -> String:
	var text: String = "halve the enemy's current HP" if _single_enemy() else "halve the current HP%s" % EffectText.target_phrase(target)
	return text.substr(0, 1).to_upper() + text.substr(1)


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return describe()


func _single_enemy() -> bool:
	return target in [Targeting.Rule.INHERIT, Targeting.Rule.OPPONENT_FRONT, Targeting.Rule.OPPONENT_SECOND, Targeting.Rule.OPPONENT_BACK]


func uses_target() -> bool:
	return true


func hurts_opponents(inherited: Targeting.Rule) -> bool:
	return not _aims_at_own_side(inherited)
