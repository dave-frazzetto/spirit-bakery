class_name DamageEffect
extends CardEffect
## Deal damage. Any hit wakes a sleeping enemy; only a card with the Rude Awakening ability ([member awakening_bonus]
## above 0) deals bonus damage to it then. An optional counter adds [member bonus_amount] per counted thing.
## Dreams (SDD 6 FR-9, FR-10, FR-18): an optional [member multiplier] counter multiplies the hit (Slumber Party: one hit;
## Moonfall: per Moonlight SPENT by its gate); [member extra_hits_per] adds hits (R.E.M., capped by [member max_extra_hits]);
## [member doubles_per_payment] doubles the base for each time the card's gate paid before in this sequence (Goodnight
## Kiss, up to [member max_doublings]). Moonlight adds nothing by itself (PRD moonlight-currency): only a spend gate's
## [member CardEffect.paid_bonus] raises the hit. Every count is read live, at each hit.

## Base damage.
@export_range(0, 99) var amount: int = 2
## Rude Awakening: extra damage when this hit wakes a sleeping target (0 = the hit just wakes it).
@export_range(0, 99) var awakening_bonus: int = 0
## What the bonus counts (cards in the sequence, sleeping or charmed enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Damage added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0
## The hit is multiplied by this count (Moonlight, living enemies...). None = x1. A count of 0
## deals 0.
@export var multiplier: CardEffect.Counter = CardEffect.Counter.NONE
## Extra hits: the effect hits 1 + this count times (R.E.M.: position in the sequence). None = one hit.
@export var extra_hits_per: CardEffect.Counter = CardEffect.Counter.NONE
## Cap on the extra hits of [member extra_hits_per] (R.E.M. 3: at most 4 hits). 0 = no cap.
@export_range(0, 99) var max_extra_hits: int = 0
## The base doubles for each time this card's spend gate has paid before in this sequence (Goodnight Kiss: paid once,
## the next resolution hits double). A resolution that does not pay adds nothing; restarts when the card re-enters.
@export var doubles_per_payment: bool = false
## Most doublings of [member doubles_per_payment] (1: at most x2, the base x 2 is the card's cap).
@export_range(0, 20) var max_doublings: int = 1
## Most damage one hit of this card does to one enemy, counters and multiplier included (Moonfall: 20). The witch's own
## bonuses and Weak come after it. 0 = no maximum.
@export_range(0, 99) var max_total: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.resolve_targets(target).is_empty():
		return
	var attacker_lives: bool = c.source.is_alive()
	for h: int in hits_for(c):
		# An attacker that Recoil defeats mid-action stops (an on-death effect has a dead source from the start).
		if attacker_lives and not c.source.is_alive():
			return
		# Targets and counts are re-read at each hit (a death earlier changes later hits).
		var targets: Array[Combatant] = c.resolve_targets(target)
		if targets.is_empty():
			return
		var base: int = base_for(c)
		var times: int = multiplier_for(c)
		if max_total > 0 and base * times > max_total:
			base = max_total
			times = 1
		for t: Combatant in targets:
			if c.engine.outcome != CombatEngine.Outcome.ONGOING:
				return
			if attacker_lives and not c.source.is_alive():
				return
			c.deal_damage(t, base, awakening_bonus, times)


## Base damage of one hit right now: amount, plus the counter bonus, plus the gate's paid bonus when it paid, doubled for
## each earlier payment of the gate ([member doubles_per_payment]). Public so the intent forecast uses the same math as
## [method apply].
func base_for(c: EffectContext) -> int:
	var base: int = c.number_of(self, amount) + bonus_amount * c.count(bonus_per) + c.bonus_of(self)
	if doubles_per_payment:
		base *= 1 << clampi(c.paid_before, 0, max_doublings)
	return base


## The count the hit is multiplied by right now (1 without a multiplier counter, never below 0).
func multiplier_for(c: EffectContext) -> int:
	if multiplier == CardEffect.Counter.NONE:
		return 1
	return maxi(0, c.count(multiplier))


## Number of hits right now: 1 + the extra-hits counter (capped by [member max_extra_hits]; never below 1).
func hits_for(c: EffectContext) -> int:
	if extra_hits_per == CardEffect.Counter.NONE:
		return 1
	return 1 + _capped_extra(c.count(extra_hits_per))


func _capped_extra(extra: int) -> int:
	extra = maxi(0, extra)
	return mini(extra, max_extra_hits) if max_extra_hits > 0 else extra


func describe() -> String:
	return describe_for(Targeting.Rule.INHERIT)


func describe_for(inherited: Targeting.Rule) -> String:
	var text: String = "Deal %d damage%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount)]
	if amount == 0 and bonus_per == CardEffect.Counter.BLOCK and bonus_amount == 1:
		text = "Deal your block as damage"
	text += EffectText.target_phrase(_text_rule(inherited))
	text += _doubling_phrase()
	text += _multiplier_phrase()
	match extra_hits_per:
		CardEffect.Counter.SEQUENCE_POSITION:
			text += " (position + 1) times"
		CardEffect.Counter.NONE:
			pass
		_:
			text += " (1 + %s) times" % _counter_noun(extra_hits_per)
	if extra_hits_per != CardEffect.Counter.NONE and max_extra_hits > 0:
		text += ", max %d hits" % (max_extra_hits + 1)
	if max_total > 0:
		text += " (max %d%s)" % [max_total, " each" if _text_rule(inherited) == Targeting.Rule.OPPONENT_ALL else ""]
	if awakening_bonus > 0:
		text += ". Rude Awakening +%d" % awakening_bonus
	return text


func _doubling_phrase() -> String:
	if not doubles_per_payment or max_doublings <= 0:
		return ""
	if max_doublings == 1:
		return ", doubled if it already paid in this sequence (max %d)" % (amount * 2)
	return ", doubled each time it paid in this sequence (max %d)" % (amount << max_doublings)


func _multiplier_phrase() -> String:
	match multiplier:
		CardEffect.Counter.MOONLIGHT:
			return " per Moonlight"
		CardEffect.Counter.SPENT:
			return " per Moonlight spent"
		CardEffect.Counter.HAND_OTHER:
			return " per other card in your hand"
		CardEffect.Counter.LIVING_ENEMY:
			return " per living enemy"
		CardEffect.Counter.SEQUENCE_CARD:
			return " per card in the sequence"
		CardEffect.Counter.SEQUENCE_POSITION:
			return " per position in the sequence"
		CardEffect.Counter.SLEEPING_ENEMY:
			return " per sleeping enemy"
		CardEffect.Counter.CHARMED_ENEMY:
			return " per charmed enemy"
		CardEffect.Counter.BLOCK:
			return " per block you have"
		CardEffect.Counter.HITS_STOPPED:
			return " per hit you stopped last turn"
	return ""


func instead_phrase() -> String:
	return "deal %d%s instead" % [instead, " each" if multiplier != CardEffect.Counter.NONE else ""]


## A hit made only of the witch's block does nothing while she has none (Pillow Avalanche).
func worth_paying(ctx: Object) -> bool:
	return amount > 0 or bonus_per != CardEffect.Counter.BLOCK or EffectText.cast(ctx).source.block > 0


## "+4 damage" (a card with a multiplier: "+3 per enemy") for the spend clause of [member CardEffect.paid_bonus].
func paid_bonus_phrase() -> String:
	if paid_bonus <= 0:
		return ""
	match multiplier:
		CardEffect.Counter.NONE:
			return "+%d damage" % paid_bonus
		CardEffect.Counter.LIVING_ENEMY:
			return "+%d per enemy" % paid_bonus
	return "+%d%s" % [paid_bonus, _multiplier_phrase()]


## A paid-only hit scaled by the Moonlight spent shows the real damage while the gate can pay ("Deal 10 damage to every enemy").
func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	if multiplier == CardEffect.Counter.SPENT and int(info.get("spent", 0)) > 0:
		var text: String = live_text(info)
		return text.substr(0, 1).to_upper() + text.substr(1)
	if bonus_per == CardEffect.Counter.BLOCK:
		return live_text(info)
	return describe_paid(inherited, prior)


## The text of a paid-only hit: "hit once more" / "hit again" when it repeats [param prior], else the plain sentence.
func describe_paid(inherited: Targeting.Rule, prior: CardEffect = null) -> String:
	var before: DamageEffect = prior as DamageEffect
	if before != null and before.amount == amount and before.multiplier == multiplier and before.extra_hits_per == extra_hits_per \
			and before.bonus_per == bonus_per and before.bonus_amount == bonus_amount and before.target == target:
		if extra_hits_per == CardEffect.Counter.NONE:
			return "hit once more"
		return "repeat the hits"
	var text: String = describe_for(inherited)
	return _with_condition(text.substr(0, 1).to_upper() + text.substr(1))


## The live numbers of this effect for [param info] (see [method CardEffect.live_text]): the damage of one hit
## ([code]value[/code], before Sequence Might and Weak, which depend on the target), the number of
## [code]hits[/code] and the pieces of the formula. A doubling card shows its first resolution. An effect that follows a
## spend gate sees [code]info.spent[/code] (what the gate would pay now) and [code]info.paid[/code].
func _live(info: Dictionary) -> Dictionary:
	var bonus: int = bonus_amount * _info_count(bonus_per, info)
	var number: int = number_for(amount, info)
	var base: int = number + bonus
	var times: int = 1 if multiplier == CardEffect.Counter.NONE else maxi(0, _info_count(multiplier, info))
	var total: int = mini(base * times, max_total) if max_total > 0 else base * times
	var hits: int = 1
	if extra_hits_per != CardEffect.Counter.NONE:
		hits += _capped_extra(_info_count(extra_hits_per, info))
	return {"base": base, "times": times, "hits": hits, "value": total, "capped": total < base * times}


static func _info_count(counter: CardEffect.Counter, info: Dictionary) -> int:
	match counter:
		CardEffect.Counter.MOONLIGHT:
			return int(info.get("moonlight", 0))
		CardEffect.Counter.SPENT:
			return int(info.get("spent", 0))
		CardEffect.Counter.HAND_OTHER:
			return int(info.get("hand_others", 0))
		CardEffect.Counter.LIVING_ENEMY:
			return int(info.get("living_enemies", 0))
		CardEffect.Counter.SEQUENCE_POSITION, CardEffect.Counter.SEQUENCE_CARD:
			return int(info.get("position", 1))
		CardEffect.Counter.CHARMED_ENEMY:
			return int(info.get("charmed", 0))
		CardEffect.Counter.BLOCK:
			return int(info.get("block", 0))
		CardEffect.Counter.HITS_STOPPED:
			return int(info.get("hits_stopped", 0))
	return 0


func live_text(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	var text: String = "Deal %d damage" % live.value
	if int(live.hits) > 1:
		text += " %d times" % live.hits
	text += EffectText.target_phrase(_text_rule(int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule))
	if awakening_bonus > 0:
		text += ". Rude Awakening +%d" % awakening_bonus
	return _with_timing(text, info)


## The rule the text names: this effect's own target, else the card's [param inherited] one.
func _text_rule(inherited: Targeting.Rule) -> Targeting.Rule:
	return inherited if target == Targeting.Rule.INHERIT else target


func live_formula(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	var plain: bool = bonus_per == CardEffect.Counter.NONE and multiplier == CardEffect.Counter.NONE \
			and extra_hits_per == CardEffect.Counter.NONE
	if plain:
		return ""
	var text: String = str(live.base)
	if bonus_per == CardEffect.Counter.BLOCK and amount == 0 and bonus_amount == 1:
		text += " block"
	if multiplier != CardEffect.Counter.NONE:
		text = "%s x %d %s" % [text, live.times, _counter_label(multiplier)]
	text += " = %d" % live.value
	if live.capped:
		text += " (the maximum)"
	if int(live.hits) > 1:
		text += " per hit, %d hits = %d" % [live.hits, int(live.value) * int(live.hits)]
	return text


static func _counter_label(counter: CardEffect.Counter) -> String:
	match counter:
		CardEffect.Counter.MOONLIGHT:
			return "Moonlight"
		CardEffect.Counter.SPENT:
			return "Moonlight spent"
		CardEffect.Counter.HAND_OTHER:
			return "other cards in hand"
		CardEffect.Counter.LIVING_ENEMY:
			return "enemies"
		CardEffect.Counter.SEQUENCE_POSITION:
			return "position"
		CardEffect.Counter.SEQUENCE_CARD:
			return "cards in the sequence"
	return ""


static func _counter_noun(counter: CardEffect.Counter) -> String:
	match counter:
		CardEffect.Counter.MOONLIGHT:
			return "Moonlight"
		CardEffect.Counter.SPENT:
			return "Moonlight spent"
		CardEffect.Counter.HAND_OTHER:
			return "other cards in your hand"
		CardEffect.Counter.LIVING_ENEMY:
			return "living enemies"
		CardEffect.Counter.SEQUENCE_CARD:
			return "cards in the sequence"
		CardEffect.Counter.SLEEPING_ENEMY:
			return "sleeping enemies"
		CardEffect.Counter.CHARMED_ENEMY:
			return "charmed enemies"
	return ""


func uses_target() -> bool:
	return true


func deals_damage() -> bool:
	return true
