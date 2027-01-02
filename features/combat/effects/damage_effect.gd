class_name DamageEffect
extends CardEffect
## Deal damage. Any hit wakes a sleeping enemy; only a card with the Rude Awakening ability ([member awakening_bonus]
## above 0) deals bonus damage to it then. An optional counter adds [member bonus_amount] per counted thing.
## Dreams (SDD 6 FR-9, FR-10, FR-18): an optional [member multiplier] counter multiplies the hit (Slumber Party: per
## living enemy; Moonfall: per card in the sequence); [member extra_hits_per] adds hits (R.E.M., capped by
## [member max_extra_hits]); [member paid_growth] makes a paid hit grow every time the card resolves (Goodnight Kiss).
## The Moonlight meter is never read (PRD new-moonlight-meter FR-8): only a lit spend gate's [member CardEffect.paid_bonus]
## and [member paid_growth] raise the hit. Every count is read live, at each hit.

## Base damage.
@export_range(0, 999, 1, "or_greater") var amount: int = 2
## Rude Awakening: extra damage when this hit wakes a sleeping target (0 = the hit just wakes it).
@export_range(0, 999, 1, "or_greater") var awakening_bonus: int = 0
## What the bonus counts (cards in the sequence, sleeping or tempted enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Damage added per counted thing.
@export_range(0, 999, 1, "or_greater") var bonus_amount: int = 0
## The hit is multiplied by this count (Moonlight, living enemies...). None = x1. A count of 0
## deals 0.
@export var multiplier: CardEffect.Counter = CardEffect.Counter.NONE
## Extra hits: the effect hits 1 + this count times (R.E.M.: position in the sequence). None = one hit.
@export var extra_hits_per: CardEffect.Counter = CardEffect.Counter.NONE
## Cap on the extra hits of [member extra_hits_per] (R.E.M. 3: at most 4 hits). 0 = no cap.
@export_range(0, 99) var max_extra_hits: int = 0
## Added to the base, while the spend gate is lit, for every time the played card already resolved (Goodnight Kiss: 3, then
## 6, then 9...; replays and echoes count, there is no maximum). A new play starts again from the base. 0 = none.
@export_range(0, 999, 1, "or_greater") var paid_growth: int = 0
## Most damage one hit of this card does to one enemy, counters and multiplier included (Moonfall: 20). The witch's own
## bonuses and Frail come after it. 0 = no maximum.
@export_range(0, 999, 1, "or_greater") var max_total: int = 0


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var first: Array[Combatant] = c.resolve_targets(target)
	if first.is_empty():
		return
	var attacker_lives: bool = c.source.is_alive()
	_strike(c, attacker_lives, func() -> Array[Combatant]: return c.resolve_targets(target))
	# A Tempted enemy (ADR tempt-hits-the-witch-and-a-second-target-at-half): after every hit on the witch, the same hits
	# on its second target (another enemy, or itself when alone), picked once per action.
	if first.any(func(t: Combatant) -> bool: return c.tempt_splits(t)):
		_strike(c, attacker_lives, func() -> Array[Combatant]:
			var out: Array[Combatant] = []
			var second: Combatant = c.tempt_target()
			if second != null:
				out.append(second)
			return out)


## Every hit of the effect on the targets [param targets_now] gives, re-read at each hit.
func _strike(c: EffectContext, attacker_lives: bool, targets_now: Callable) -> void:
	for h: int in hits_for(c):
		# An attacker that Recoil defeats mid-action stops (an on-death effect has a dead source from the start).
		if attacker_lives and not c.source.is_alive():
			return
		# Targets and counts are re-read at each hit (a death earlier changes later hits).
		var targets: Array[Combatant] = targets_now.call()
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


## Base damage of one hit right now: amount, plus the counter bonus, plus the gate's paid bonus and the growth
## ([member paid_growth]) while lit. Public so the intent forecast uses the same math as [method apply].
func base_for(c: EffectContext) -> int:
	return c.number_of(self, amount) + bonus_amount * c.count(bonus_per) + c.bonus_of(self) + _growth_for(c)


## The growth so far: [member paid_growth] per earlier resolution of the entry (the one going on is already counted in).
func _growth_for(c: EffectContext) -> int:
	if not c.paid or c.entry == null:
		return 0
	return paid_growth * maxi(0, c.entry.times_resolved - 1)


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
	if bonus_per == CardEffect.Counter.HITS_STOPPED:
		text = "Deal %d damage. +%d damage per hit your block stopped last turn" % [amount, bonus_amount]
	if amount == 0 and bonus_per == CardEffect.Counter.BLOCK and bonus_amount > 0:
		match bonus_amount:
			1:
				text = "Deal your block as damage"
			2:
				text = "Deal twice your block as damage"
			_:
				text = "Deal %d times your block as damage" % bonus_amount
	text += EffectText.target_phrase(_text_rule(inherited))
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
		text += ", max %d%s" % [max_total, " each" if _text_rule(inherited) == Targeting.Rule.OPPONENT_ALL else ""]
	if awakening_bonus > 0:
		text += ". Rude Awakening +%d" % awakening_bonus
	return text


func _multiplier_phrase() -> String:
	return CardEffect.per_phrase(multiplier)


func instead_phrase() -> String:
	return "deal %d%s instead" % [instead, " each" if multiplier != CardEffect.Counter.NONE else ""]


## "+4 damage" (a card with a multiplier: "+3 per enemy") for the spend clause of [member CardEffect.paid_bonus],
## and what [member paid_growth] adds each time.
func paid_bonus_phrase() -> String:
	var phrases: PackedStringArray = []
	if paid_bonus > 0:
		phrases.append(_plain_bonus_phrase())
	if paid_growth > 0:
		phrases.append("+%d damage after each time this card resolves this turn" % paid_growth)
	return ", ".join(phrases)


func _plain_bonus_phrase() -> String:
	match multiplier:
		CardEffect.Counter.NONE:
			return "+%d damage" % paid_bonus
		CardEffect.Counter.LIVING_ENEMY:
			return "+%d per enemy" % paid_bonus
	return "+%d%s" % [paid_bonus, _multiplier_phrase()]


## A paid-only hit scaled by a counter shows the real damage while the clause is lit ("Deal 15 damage to every enemy").
func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, info: Dictionary) -> String:
	if multiplier != CardEffect.Counter.NONE:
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
## ([code]value[/code], before Sequence Might and Frail, which depend on the target), the number of
## [code]hits[/code] and the pieces of the formula. A growing card ([member paid_growth]) shows its first resolution.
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
		CardEffect.Counter.HAND_OTHER:
			return int(info.get("hand_others", 0))
		CardEffect.Counter.LIVING_ENEMY:
			return int(info.get("living_enemies", 0))
		CardEffect.Counter.SEQUENCE_POSITION, CardEffect.Counter.SEQUENCE_CARD:
			return int(info.get("position", 1))
		CardEffect.Counter.TEMPTED_ENEMY:
			return int(info.get("tempted", 0))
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
	if bonus_per == CardEffect.Counter.BLOCK and amount == 0 and bonus_amount > 0:
		text = "%d block" % _info_count(CardEffect.Counter.BLOCK, info)
		if bonus_amount > 1:
			text += " x %d" % bonus_amount
	elif bonus_per == CardEffect.Counter.HITS_STOPPED:
		text = "%d + %d x %d hits stopped" % [int(live.base) - bonus_amount * _info_count(bonus_per, info), bonus_amount, _info_count(bonus_per, info)]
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
		CardEffect.Counter.HAND_OTHER:
			return "other cards in hand"
		CardEffect.Counter.LIVING_ENEMY:
			return "enemies"
		CardEffect.Counter.SEQUENCE_POSITION:
			return "position"
		CardEffect.Counter.SEQUENCE_CARD:
			return "cards in the sequence"
		CardEffect.Counter.BLOCK:
			return "block"
	return ""


static func _counter_noun(counter: CardEffect.Counter) -> String:
	match counter:
		CardEffect.Counter.HAND_OTHER:
			return "other cards in your hand"
		CardEffect.Counter.LIVING_ENEMY:
			return "living enemies"
		CardEffect.Counter.SEQUENCE_CARD:
			return "cards in the sequence"
		CardEffect.Counter.SLEEPING_ENEMY:
			return "sleeping enemies"
		CardEffect.Counter.TEMPTED_ENEMY:
			return "Tempted enemies"
	return ""


func uses_target() -> bool:
	return true


func deals_damage() -> bool:
	return true


func strengthened(damage_percent: int, _block_percent: int) -> CardEffect:
	var copy: DamageEffect = duplicate() as DamageEffect
	copy.amount = CardEffect.scaled(amount, damage_percent)
	copy.instead = CardEffect.scaled(instead, damage_percent)
	copy.bonus_amount = CardEffect.scaled(bonus_amount, damage_percent)
	copy.max_total = CardEffect.scaled(max_total, damage_percent)
	return copy
