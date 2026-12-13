class_name GainMoonlightEffect
extends CardEffect
## The witch gains Moonlight (SDD 6 FR-9): [member amount] plus [member bonus_amount] per counted thing (Deep Sleep:
## 1 per card in the sequence, itself included, FR-22). Repeats on every resolution (FR-14).

## Moonlight gained.
@export_range(0, 99) var amount: int = 1
## What the bonus counts (cards in the sequence, Moonlight, living enemies...).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Moonlight added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	c.gain_moonlight(amount + bonus_amount * c.count(bonus_per))


func describe() -> String:
	if amount == 0 and bonus_per != CardEffect.Counter.NONE:
		return "Gain %d Moonlight%s" % [bonus_amount, _per_phrase(bonus_per)]
	return "Gain %d Moonlight%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount)]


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
	return ""
