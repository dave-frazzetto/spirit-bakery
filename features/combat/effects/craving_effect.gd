class_name CravingEffect
extends CardEffect
## Every Tempted enemy gains Craving ([CravingStatus]): its hits on itself or the other enemies deal that much more. Put it after a
## Tempt on the same card to reach the enemies that card tempts.

const STATUS: StatusEffect = preload("res://data/statuses/craving.tres")

## Craving each Tempted enemy gains.
@export_range(0, 999, 1, "or_greater") var amount: int = 1
## The amount is multiplied by this count (Jealous Spark: the cards in the sequence). None = x1.
@export var multiplier: CardEffect.Counter = CardEffect.Counter.NONE


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var stacks: int = amount + c.bonus_of(self)
	if multiplier != CardEffect.Counter.NONE:
		stacks *= c.count(multiplier)
	if stacks <= 0:
		return
	for enemy: Combatant in c.engine.enemies.duplicate():
		if enemy.is_tempted():
			c.apply_status(enemy, STATUS, stacks)


func describe() -> String:
	return _text(amount, CardEffect.per_phrase(multiplier))


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return _with_condition(_lower_first(describe()))


func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	if multiplier != CardEffect.Counter.NONE:
		return _with_condition(_lower_first(_text(amount * maxi(0, DamageEffect._info_count(multiplier, info)), "")), info)
	return describe_paid(inherited, prior)


func paid_bonus_phrase() -> String:
	return "+%d Craving" % paid_bonus if paid_bonus > 0 else ""


static func _text(stacks: int, per: String) -> String:
	return "Tempted enemies gain %d Craving%s" % [stacks, per]
