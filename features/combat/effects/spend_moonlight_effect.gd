class_name SpendMoonlightEffect
extends CardEffect
## The spend gate of the Moonlight currency (PRD moonlight-currency FR-3, FR-4; ADR
## moonlight-is-a-per-turn-currency-spent-through-a-spend-gate). It pays on EVERY resolution of its card it can afford
## (the first play and every replay; no per-sequence limit, no cap) and records on the resolution's context whether it
## paid and how much ([member EffectContext.paid], [member EffectContext.spent]). The effects after it in the card's list
## follow: [member CardEffect.if_paid] ones happen only when it paid (ACTIVATE: "Spend 2: Draw 2 cards"),
## [member CardEffect.paid_bonus] ones add to their own number (EMPOWER: "Deal 4. Spend 2: +4 damage"), and with
## [member all] it drains the whole pool for per-point effects (SPEND ALL: counter SPENT). When the pool is short it does
## nothing else (nor when paying would change nothing, [method CardEffect.worth_paying]): a card with no unconditional effect shows a fizzle, an EMPOWER card just plays its base part.

## Moonlight paid per resolution (ignored with [member all]).
@export_range(0, 99) var cost: int = 2
## Spend ALL the Moonlight in the pool (it pays when the pool holds at least 1) instead of a fixed [member cost].
@export var all: bool = false


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if not changes_something(c):
		c.paid = false
		c.spent = 0
		if not c.replay and not _card_has_base(c):
			c.fail("Nothing to gain")
		return
	var pool: int = c.moonlight()
	var amount: int = pool if all else cost
	if (all and pool <= 0) or not c.spend_moonlight(amount):
		c.paid = false
		c.spent = 0
		# Only the first resolution reports it: a replay of an unpayable spender would queue a popup per replay.
		if not c.replay and not _card_has_base(c):
			c.fail("Not enough Moonlight")
		return
	c.record_payment(amount)


## False when every paid effect of this gate (up to the next gate) says the payment would be wasted. One that would change
## something is enough to pay (Masquerade's Smitten, with everyone charmed already).
func changes_something(c: EffectContext) -> bool:
	if c.entry == null:
		return true
	var effects: Array[CardEffect] = c.entry.effects()
	var any_paid: bool = false
	for i: int in range(effects.find(self) + 1, effects.size()):
		var effect: CardEffect = effects[i]
		if effect is SpendMoonlightEffect:
			break
		if effect == null or not (effect.if_paid or effect.paid_bonus > 0):
			continue
		any_paid = true
		if not effect.if_paid or effect.worth_paying(c):
			return true
	return not any_paid


## Whether the card resolving has an effect that happens without the gate (so a short pool fizzles quietly).
func _card_has_base(c: EffectContext) -> bool:
	if c.entry == null or c.entry.is_enemy():
		return false
	for effect: CardEffect in c.entry.effects():
		if effect != null and not effect is SpendMoonlightEffect and not effect.if_paid:
			return true
	return false


## Whether a pool of [code]info.moonlight[/code] pays the gate (the live hook of [method CardEffect.live_text]: the card
## lights its spend clause by it). Never while the gate is in [code]info.idle_gates[/code]: paying now would change nothing.
func would_pay(info: Dictionary) -> bool:
	if (info.get("idle_gates", []) as Array).has(self):
		return false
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
