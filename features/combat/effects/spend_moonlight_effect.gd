class_name SpendMoonlightEffect
extends CardEffect
## The spend gate of the Moonlight meter (PRD new-moonlight-meter FR-4..FR-6; ADR
## moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played). It pays ONCE, on its entry's first
## resolution, automatically: with enough Moonlight the cost is subtracted and the entry is LIT, otherwise it is UNLIT and
## nothing is subtracted. The result is stored on the [SequenceEntry] ([member SequenceEntry.gate_paid]) and never
## recomputed: every replay of a lit entry fires the paid effects again without paying, an unlit one never retries. It
## always pays when it can, whatever the paid effects would change. The effects after it follow:
## [member CardEffect.if_paid] ones happen only when the entry is lit ("Spend 5: Deal 5 damage"),
## [member CardEffect.paid_bonus] ones add to their own number. A card has at most one gate (a cauldron merge sums two
## into one, [CardMerger]). With [member all] it takes the whole meter on that first resolution (counter SPENT).
## Short on the first resolution, a card with no unconditional effect shows a fizzle, an EMPOWER card just plays its base part.

## Moonlight paid, once (ignored with [member all]).
@export_range(0, 99) var cost: int = 2
## Spend ALL the Moonlight in the meter (it pays when it holds at least 1) instead of a fixed [member cost].
@export var all: bool = false


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var entry: SequenceEntry = c.entry
	if entry != null and entry.gate_evaluated:
		if entry.gate_paid:
			c.record_payment(entry.gate_spent)
		else:
			c.paid = false
			c.spent = 0
		return
	var pool: int = c.moonlight()
	var amount: int = pool if all else cost
	var paid_now: bool = not (all and pool <= 0) and c.spend_moonlight(amount)
	if entry != null:
		entry.gate_evaluated = true
		entry.gate_paid = paid_now
		entry.gate_spent = amount if paid_now else 0
	if not paid_now:
		c.paid = false
		c.spent = 0
		if not c.replay and not _card_has_base(c):
			c.fail("Not enough Moonlight")
		return
	c.record_payment(amount)


## Whether the card resolving has an effect that happens without the gate (so a short pool fizzles quietly).
func _card_has_base(c: EffectContext) -> bool:
	if c.entry == null or c.entry.is_enemy():
		return false
	for effect: CardEffect in c.entry.effects():
		if effect != null and not effect is SpendMoonlightEffect and not effect.if_paid:
			return true
	return false


## Whether a meter of [code]info.moonlight[/code] pays the gate (the live hook of [method CardEffect.live_text]: the card
## lights its spend clause by it).
func would_pay(info: Dictionary) -> bool:
	var pool: int = int(info.get("moonlight", 0))
	return pool > 0 if all else pool >= cost


## The Moonlight the gate would spend from the pool in [param info]: 0 when it cannot pay.
func would_spend(info: Dictionary) -> int:
	if not would_pay(info):
		return 0
	return int(info.get("moonlight", 0)) if all else cost


## The clause opener the card text uses: "Spend 2:" or "Spend all:".
func clause_prefix() -> String:
	return "Spend all:" if all else "Spend %d:" % cost


func describe() -> String:
	return "Spend all your Moonlight" if all else "Spend %d Moonlight" % cost
