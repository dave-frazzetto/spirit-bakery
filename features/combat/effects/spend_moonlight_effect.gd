class_name SpendMoonlightEffect
extends CardEffect
## The spend gate of the Moonlight meter (PRD new-moonlight-meter FR-4..FR-7; ADR
## moonlight-spenders-pay-when-played). It pays ONCE, when the card is PLAYED, before the replay
## ([method CombatEngine._pay_spend_gate]): with enough FREE Moonlight the fixed [member cost] moves from free to locked
## (it stays locked while the card is in the sequence, ADR moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break;
## a break frees it and keeps the free Moonlight, ADR moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight)
## and the entry is LIT, otherwise it is UNLIT and nothing is taken. The result is stored on the [SequenceEntry]
## ([member SequenceEntry.gate_paid]) and never recomputed: every resolution of a lit entry fires the paid effects
## without paying, an unlit one never retries. (An entry the engine did not pay at play time pays here, on its first
## resolution: a fallback for effects resolved outside [method CombatEngine.play_card].) It always pays when it can, whatever the paid effects would change. The effects after it follow:
## [member CardEffect.if_paid] ones happen only when the entry is lit ("Spend 5: Deal 5 damage"),
## [member CardEffect.paid_bonus] ones add to their own number. A card has at most one gate (a cauldron merge sums two
## into one, [CardMerger]). Short on the first resolution, a card with no unconditional effect shows a fizzle, an EMPOWER
## card just plays its base part.

## Moonlight paid, once.
@export_range(0, 99) var cost: int = 2


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	var entry: SequenceEntry = c.entry
	if entry != null and entry.gate_evaluated:
		c.paid = entry.gate_paid
		if not c.paid and not c.replay and not _card_has_base(c):
			c.fail(_unlit_reason(c))
		return
	var paid_now: bool = c.source.is_witch and not c.engine.familiar_swallowed() and pay(c.engine, entry)
	if entry != null:
		entry.gate_evaluated = true
		entry.gate_paid = paid_now
		# The view learns lit / unlit from this event, in playback order (the column's icon, the meter's flash).
		var resolved: CombatEvent = c.make_event(CombatEvent.Type.GATE_RESOLVED, c.source, cost)
		resolved.text = "lit" if paid_now else "unlit"
		c.engine.record(resolved)
	c.paid = paid_now
	if not paid_now and not c.replay and not _card_has_base(c):
		c.fail(_unlit_reason(c))


## Takes the cost from this gate's meter; false and nothing taken when it holds less. [SpendFearEffect] pays with Fear.
func pay(engine: CombatEngine, entry: SequenceEntry) -> bool:
	return engine.spend_moonlight(cost, entry)


func _unlit_reason(c: EffectContext) -> String:
	return "The familiar is swallowed" if c.engine.familiar_swallowed() else _short_text()


func _short_text() -> String:
	return "Not enough Moonlight"


## Whether the card resolving has an effect that happens without the gate (so a short meter fizzles quietly).
func _card_has_base(c: EffectContext) -> bool:
	if c.entry == null or c.entry.is_enemy():
		return false
	for effect: CardEffect in c.entry.effects():
		if effect != null and not effect is SpendMoonlightEffect and not effect.if_paid:
			return true
	return false


## Whether a meter of [code]info.moonlight[/code] (FREE Moonlight; locked never counts) pays the gate (the live hook of [method CardEffect.live_text]: the card
## lights its spend clause by it). Never while the familiar is swallowed ([code]info.spend_locked[/code]).
func would_pay(info: Dictionary) -> bool:
	return not info.get("spend_locked", false) and int(info.get("moonlight", 0)) >= cost


## The clause opener of the plain card text: "Spend 2:" (the card view draws a moon and the number instead: "(moon)2:").
func clause_prefix() -> String:
	return "Spend %d:" % cost


func describe() -> String:
	return "Spend %d Moonlight" % cost


## The gate is the card's cost, not a utility effect ([method CardKindPalette.role_of]: a spender is yellow anyway).
func is_utility(_inherited: Targeting.Rule) -> bool:
	return false
