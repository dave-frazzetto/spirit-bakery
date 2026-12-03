class_name DamageEffect
extends CardEffect
## Deal damage. A hit on a sleeping enemy wakes it with the Awakening bonus ([member CombatSettings.wake_bonus]
## plus [member awakening_bonus]); an optional counter adds [member bonus_amount] per counted thing.

## Base damage.
@export_range(0, 99) var amount: int = 2
## Extra Awakening damage when this hit wakes a sleeping target (on top of the settings' wake bonus).
@export_range(0, 99) var awakening_bonus: int = 0
## What the bonus counts (cards in the sequence, sleeping or charmed enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Damage added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var targets: Array[Combatant] = c.resolve_targets(target)
	if targets.is_empty():
		return
	var total: int = amount + bonus_amount * c.count(bonus_per)
	for t: Combatant in targets:
		if c.engine.outcome != CombatEngine.Outcome.ONGOING:
			return
		c.deal_damage(t, total, awakening_bonus)


func describe() -> String:
	var text: String = "Deal %d damage%s%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount), EffectText.target_phrase(target)]
	if awakening_bonus > 0:
		text += ". Awakening +%d" % awakening_bonus
	return text


func uses_target() -> bool:
	return true
