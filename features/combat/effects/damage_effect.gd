class_name DamageEffect
extends CardEffect
## Deal damage. Any hit wakes a sleeping enemy; only a card with the Rude Awakening ability ([member awakening_bonus]
## above 0) deals bonus damage to it then. An optional counter adds [member bonus_amount] per counted thing.
## Dreams (SDD 6 FR-9, FR-10, FR-18): the witch's Moonlight is added to the base of every hit on an enemy, then an
## optional [member multiplier] counter multiplies the hit (Moonfall, Goodnight Kiss, Slumber Party: one hit);
## [member extra_hits_per] adds hits (R.E.M.); [member doubles_each_resolution] doubles the base on each resolution
## of the entry within one sequence (Goodnight Kiss). Every count is read live, at each hit.

## Base damage.
@export_range(0, 99) var amount: int = 2
## Rude Awakening: extra damage when this hit wakes a sleeping target (0 = the hit just wakes it).
@export_range(0, 99) var awakening_bonus: int = 0
## What the bonus counts (cards in the sequence, sleeping or charmed enemies).
@export var bonus_per: CardEffect.Counter = CardEffect.Counter.NONE
## Damage added per counted thing.
@export_range(0, 99) var bonus_amount: int = 0
## The hit (base + Moonlight) is multiplied by this count (Moonlight, living enemies...). None = x1. A count of 0
## deals 0.
@export var multiplier: CardEffect.Counter = CardEffect.Counter.NONE
## Extra hits: the effect hits 1 + this count times (R.E.M.: position in the sequence). None = one hit.
@export var extra_hits_per: CardEffect.Counter = CardEffect.Counter.NONE
## The base doubles each time the entry resolves within one sequence (2, 4, 8...; restarts when the card re-enters).
@export var doubles_each_resolution: bool = false

## Largest doubling exponent, so a very long replay cannot overflow.
const MAX_DOUBLINGS: int = 20


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.resolve_targets(target).is_empty():
		return
	for h: int in hits_for(c):
		# Targets and counts are re-read at each hit (a death earlier changes later hits); Moonlight is read by the
		# damage pipeline at every single hit.
		var targets: Array[Combatant] = c.resolve_targets(target)
		if targets.is_empty():
			return
		var base: int = base_for(c)
		var times: int = multiplier_for(c)
		for t: Combatant in targets:
			if c.engine.outcome != CombatEngine.Outcome.ONGOING:
				return
			c.deal_damage(t, base, awakening_bonus, times)


## Base damage of one hit right now (before Moonlight): amount, doubled per resolution, plus the counter bonus.
## Public so the intent forecast uses the same math as [method apply].
func base_for(c: EffectContext) -> int:
	var base: int = amount
	if doubles_each_resolution and c.entry != null:
		base *= 1 << clampi(c.entry.times_resolved - 1, 0, MAX_DOUBLINGS)
	return base + bonus_amount * c.count(bonus_per)


## The count the hit is multiplied by right now (1 without a multiplier counter, never below 0).
func multiplier_for(c: EffectContext) -> int:
	if multiplier == CardEffect.Counter.NONE:
		return 1
	return maxi(0, c.count(multiplier))


## Number of hits right now: 1 + the extra-hits counter (never below 1).
func hits_for(c: EffectContext) -> int:
	if extra_hits_per == CardEffect.Counter.NONE:
		return 1
	return 1 + maxi(0, c.count(extra_hits_per))


func describe() -> String:
	return describe_for(Targeting.Rule.INHERIT)


func describe_for(inherited: Targeting.Rule) -> String:
	var text: String = "Deal %d damage%s%s" % [amount, CardEffect.counter_phrase(bonus_per, bonus_amount),
			EffectText.target_phrase(_text_rule(inherited))]
	if doubles_each_resolution:
		text += ", doubled each time it resolves this sequence"
	match multiplier:
		CardEffect.Counter.MOONLIGHT:
			text += ", multiplied by Moonlight"
		CardEffect.Counter.LIVING_ENEMY:
			text += " for each living enemy"
		CardEffect.Counter.SEQUENCE_CARD:
			text += ", multiplied by the cards in the sequence"
		CardEffect.Counter.SEQUENCE_POSITION:
			text += ", multiplied by its position in the sequence"
		CardEffect.Counter.SLEEPING_ENEMY:
			text += " for each sleeping enemy"
		CardEffect.Counter.CHARMED_ENEMY:
			text += " for each charmed enemy"
	match extra_hits_per:
		CardEffect.Counter.SEQUENCE_POSITION:
			text += " (position + 1) times"
		CardEffect.Counter.NONE:
			pass
		_:
			text += " (1 + %s) times" % _counter_noun(extra_hits_per)
	if awakening_bonus > 0:
		text += ". Rude Awakening +%d" % awakening_bonus
	return text


## The live numbers of this effect for [param info] (see [method CardEffect.live_text]): the damage of one hit
## ([code]value[/code], before Sequence Might and Weak, which depend on the target), the number of
## [code]hits[/code] and the pieces of the formula. A doubling card shows its first resolution.
func _live(info: Dictionary) -> Dictionary:
	var moonlight: int = int(info.get("moonlight", 0))
	var bonus: int = bonus_amount * _info_count(bonus_per, info)
	var base: int = amount + bonus + moonlight
	var times: int = 1 if multiplier == CardEffect.Counter.NONE else maxi(0, _info_count(multiplier, info))
	var hits: int = 1
	if extra_hits_per != CardEffect.Counter.NONE:
		hits += maxi(0, _info_count(extra_hits_per, info))
	return {"base": base, "times": times, "hits": hits, "value": base * times, "moonlight": moonlight, "bonus": bonus}


static func _info_count(counter: CardEffect.Counter, info: Dictionary) -> int:
	match counter:
		CardEffect.Counter.MOONLIGHT:
			return int(info.get("moonlight", 0))
		CardEffect.Counter.LIVING_ENEMY:
			return int(info.get("living_enemies", 0))
		CardEffect.Counter.SEQUENCE_POSITION, CardEffect.Counter.SEQUENCE_CARD:
			return int(info.get("position", 1))
	return 0


func live_text(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	var text: String = "Deal %d damage" % live.value
	if int(live.hits) > 1:
		text += " %d times" % live.hits
	text += EffectText.target_phrase(_text_rule(int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule))
	if awakening_bonus > 0:
		text += ". Rude Awakening +%d" % awakening_bonus
	return _with_timing(text)


## The rule the text names: this effect's own target, else the card's [param inherited] one.
func _text_rule(inherited: Targeting.Rule) -> Targeting.Rule:
	return inherited if target == Targeting.Rule.INHERIT else target


func live_formula(info: Dictionary) -> String:
	var live: Dictionary = _live(info)
	var plain: bool = int(live.moonlight) == 0 and bonus_per == CardEffect.Counter.NONE \
			and multiplier == CardEffect.Counter.NONE and extra_hits_per == CardEffect.Counter.NONE
	if plain:
		return ""
	var inner: String = str(amount + int(live.bonus))
	if int(live.moonlight) > 0:
		inner += " + %d Moonlight" % live.moonlight
	var text: String = inner
	if multiplier != CardEffect.Counter.NONE:
		text = "(%s) x %d %s" % [inner, live.times, _counter_label(multiplier)]
	text += " = %d" % live.value
	if int(live.hits) > 1:
		text += " per hit, %d hits = %d" % [live.hits, int(live.value) * int(live.hits)]
	return text


static func _counter_label(counter: CardEffect.Counter) -> String:
	match counter:
		CardEffect.Counter.MOONLIGHT:
			return "Moonlight"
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
