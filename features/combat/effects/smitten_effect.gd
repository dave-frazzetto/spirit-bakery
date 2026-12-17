class_name SmittenEffect
extends CardEffect
## Every charmed enemy gains Smitten ([SmittenStatus]): its hits on the other enemies deal that much more. Put it after a
## Charm on the same card to reach the enemies that card charms.

const STATUS: StatusEffect = preload("res://data/statuses/smitten.tres")

## Smitten each charmed enemy gains.
@export_range(0, 99) var amount: int = 1
## The amount is multiplied by this count (Jealous Spark: the Moonlight spent). None = x1.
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
		if enemy.is_charmed():
			c.apply_status(enemy, STATUS, stacks)


func worth_paying(ctx: Object) -> bool:
	return EffectText.cast(ctx).engine.enemies.any(func(e: Combatant) -> bool: return e.is_charmed() and not e.is_immune(STATUS.id))


func describe() -> String:
	if amount == 1 and multiplier == CardEffect.Counter.SPENT:
		return "Charmed enemies gain it as Smitten"
	return _text(amount, GainMoonlightEffect._per_phrase(multiplier))


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return _with_condition(_lower_first(describe()))


func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	if multiplier == CardEffect.Counter.SPENT and int(info.get("spent", 0)) > 0:
		return _with_condition(_lower_first(_text(amount * int(info["spent"]), "")), info)
	return describe_paid(inherited, prior)


func paid_bonus_phrase() -> String:
	return "+%d Smitten" % paid_bonus if paid_bonus > 0 else ""


static func _text(stacks: int, per: String) -> String:
	return "Charmed enemies gain %d Smitten%s" % [stacks, per]
