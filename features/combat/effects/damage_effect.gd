class_name DamageEffect
extends CardEffect
## Deal damage. Any hit wakes a sleeping enemy; only a card with the Rude Awakening ability ([member awakening_bonus]
## above 0) deals bonus damage to it then. An optional counter adds [member bonus_amount] per counted thing.

## Base damage.
@export_range(0, 99) var amount: int = 2
## Rude Awakening: extra damage when this hit wakes a sleeping target (0 = the hit just wakes it).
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
		text += ". Rude Awakening +%d" % awakening_bonus
	return text


func uses_target() -> bool:
	return true
