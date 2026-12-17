class_name DrawEffect
extends CardEffect
## Draw cards (witch only). Reshuffles the discard pile when the draw pile runs dry; draws fewer when both
## are empty. No per-turn limit (SDD 6 FR-6). A lit spend gate adds [member CardEffect.paid_bonus] cards. An optional
## [member multiplier] counter scales the draw (Dreamweaver: 1 card per card in the sequence), capped by
## [member max_total].

@export_range(1, 10) var count: int = 1
## The draw is multiplied by this count (cards in the sequence...). None = x1. A count of 0 draws nothing.
@export var multiplier: CardEffect.Counter = CardEffect.Counter.NONE
## Most cards one resolution draws (Dreamweaver: 4). 0 = no maximum.
@export_range(0, 20) var max_total: int = 0


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var times: int = 1 if multiplier == CardEffect.Counter.NONE else maxi(0, c.count(multiplier))
	c.draw(_capped((count + c.bonus_of(self)) * times))


func _capped(cards: int) -> int:
	return mini(cards, max_total) if max_total > 0 else cards


func describe() -> String:
	var text: String = _cards_text(count) + CardEffect.per_phrase(multiplier)
	if max_total > 0:
		text += " (max %d)" % max_total
	return text


static func _cards_text(cards: int) -> String:
	return "Draw %d card%s" % [cards, "" if cards == 1 else "s"]


## A draw scaled by a counter shows the cards it would draw now ("Draw 3 cards"); a plain draw keeps its text.
func live_text(info: Dictionary) -> String:
	if multiplier == CardEffect.Counter.NONE:
		return super(info)
	return _with_timing(_cards_text(_live_cards(info)), info)


func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	if multiplier == CardEffect.Counter.NONE:
		return describe_paid(inherited, prior)
	return _with_condition(_cards_text(_live_cards(info)), info)


func live_formula(info: Dictionary) -> String:
	if multiplier == CardEffect.Counter.NONE:
		return ""
	var times: int = maxi(0, DamageEffect._info_count(multiplier, info))
	var text: String = "%d x %d %s = %d" % [count, times, DamageEffect._counter_label(multiplier), count * times]
	if max_total > 0 and count * times > max_total:
		text += ", max %d" % max_total
	return text


func _live_cards(info: Dictionary) -> int:
	return _capped(count * maxi(0, DamageEffect._info_count(multiplier, info)))


func paid_bonus_phrase() -> String:
	return "draw %d more" % paid_bonus if paid_bonus > 0 else ""
