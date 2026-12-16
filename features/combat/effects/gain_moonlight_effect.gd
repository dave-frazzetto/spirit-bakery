class_name GainMoonlightEffect
extends CardEffect
## The witch gains Moonlight, her per-turn currency (PRD moonlight-currency): [member amount] plus [member bonus_amount]
## per counted thing (Deep Sleep: 1 per card in the sequence, Moon Pool: 1 per other card in hand) plus the spend gate's
## [member CardEffect.paid_bonus] when it paid, at most [member max_amount] when that is set. Repeats on every resolution
## (FR-14).

## Moonlight gained.
@export_range(0, 99) var amount: int = 1
## What the bonus counts (cards in the sequence, other cards in hand, living enemies...).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Moonlight added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0
## Most Moonlight one resolution gains (Deep Sleep, Moon Pool: 3). 0 = no cap.
@export_range(0, 99) var max_amount: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var gained: int = amount + bonus_amount * c.count(bonus_per) + c.bonus_of(self)
	if max_amount > 0:
		gained = mini(gained, max_amount)
	c.gain_moonlight(gained)


func describe() -> String:
	var text: String
	if amount == 0 and bonus_per != CardEffect.Counter.NONE:
		text = "Gain %d Moonlight%s" % [bonus_amount, _per_phrase(bonus_per)]
	else:
		text = "Gain %d Moonlight%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount)]
	if max_amount > 0:
		text += " (max %d)" % max_amount
	return text


func paid_bonus_phrase() -> String:
	return "+%d Moonlight" % paid_bonus if paid_bonus > 0 else ""


func describe_paid(inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	var text: String = describe_for(inherited)
	return text.substr(0, 1).to_lower() + text.substr(1)


static func _per_phrase(counter: CardEffect.Counter) -> String:
	match counter:
		CardEffect.Counter.SEQUENCE_CARD:
			return " per card in the sequence"
		CardEffect.Counter.SEQUENCE_POSITION:
			return " per position in the sequence"
		CardEffect.Counter.LIVING_ENEMY:
			return " per living enemy"
		CardEffect.Counter.SLEEPING_ENEMY:
			return " per sleeping enemy"
		CardEffect.Counter.CHARMED_ENEMY:
			return " per charmed enemy"
		CardEffect.Counter.MOONLIGHT:
			return " per Moonlight"
		CardEffect.Counter.SPENT:
			return " per Moonlight spent"
		CardEffect.Counter.HAND_OTHER:
			return " per other card in your hand"
	return ""
