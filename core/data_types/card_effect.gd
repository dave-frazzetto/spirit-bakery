@abstract
class_name CardEffect
extends Resource
## Base class of every effect in the effect library.
##
## Cards and enemy actions only LIST effects with values; they hold no code.
## Each concrete effect is one small script in `features/combat/effects/` that
## extends this class and overrides [method apply] and [method describe].
## Player and enemy effects use identical logic.

## When the effect happens along the replays of its sequence entry (PRD dream-deck).
enum Timing {
	ALWAYS, ## Every time the entry resolves.
	ONCE, ## Only the first time the entry resolves (never on replays): for draw, mana and other engines.
	AFTERIMAGE, ## Only on replays (never the first time): rewards placing the card early in the sequence.
}

## Something an effect can count for a bonus ("+2 per card in the sequence").
enum Counter {
	NONE, ## No bonus.
	SEQUENCE_CARD, ## Player cards in the sequence right now (this one included).
	SLEEPING_ENEMY, ## Living enemies that are asleep.
	CHARMED_ENEMY, ## Living enemies that are charmed.
	MOONLIGHT, ## The witch's Moonlight pool right now (read live; no card needs it since Moonlight became a currency).
	LIVING_ENEMY, ## Living enemies right now (the target included).
	SEQUENCE_POSITION, ## This card's position in the sequence (1 = first).
	SPENT, ## The Moonlight the spend gate paid on this resolution (see [SpendMoonlightEffect]); 0 when it did not pay.
	HAND_OTHER, ## Other cards in the hand when this card was played (the card itself is out of it), a snapshot.
}

## Who this effect hits. [code]INHERIT[/code] uses the card's / action's rule.
@export var target: Targeting.Rule = Targeting.Rule.INHERIT
## When the effect happens along the replays (Always, Once = first resolution only, Afterimage = replays only).
@export var timing: Timing = Timing.ALWAYS
## Moonlight currency: the effect happens only when the card's spend gate ([SpendMoonlightEffect]) paid on this
## resolution (ACTIVATE shape: "Spend 2: Draw 2 cards"). Put it after its gate in the card's effect list.
@export var if_paid: bool = false
## Moonlight currency: added to the effect's own number (damage per hit, block, Moonlight, Shield, cards...) when the
## gate paid on this resolution (EMPOWER shape: "Deal 4. Spend 2: +4 damage"). 0 = none.
@export_range(0, 99) var paid_bonus: int = 0


## Applies the effect. [param ctx] is the combat effect context provided by the
## combat feature (an `EffectContext`); it is typed as Object here so the core
## data types do not depend on the combat module.
@abstract func apply(ctx: Object) -> void


## Short human readable text used to build card / intent descriptions.
func describe() -> String:
	return ""


## Whether the effect picks combatants by its target rule (damage, block, status...). False for effects that
## ignore targets (draw, mana, echo, made cards), so aiming them changes nothing.
func uses_target() -> bool:
	return false


## Whether the effect hits for damage (the star percents of [method CardData.get_live_formula] apply to it).
func deals_damage() -> bool:
	return false


## Whether the effect happens on this resolution ([param replay] = the entry already resolved before).
func happens(replay: bool) -> bool:
	match timing:
		Timing.ONCE:
			return not replay
		Timing.AFTERIMAGE:
			return replay
	return true


## Player-facing text of this effect when it sits in a card's spend clause ("Spend 2: ...") as an [member if_paid]
## effect. [param prior] is the effect before it in the list (null for none), for effects that repeat it ("hit once more").
## Capitalised like a sentence; the default is the effect's own text.
func describe_paid(inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	var text: String = describe_for(inherited)
	return text.substr(0, 1).to_upper() + text.substr(1)


## [method describe_paid] with the live numbers of [param info] (an effect whose paid text changes with what the gate
## would spend, like Moonfall's damage). The default is the plain paid text.
func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, _info: Dictionary) -> String:
	return describe_paid(inherited, prior)


## The "+N damage" style phrase this effect adds to the spend clause for its [member paid_bonus]. Empty by default.
func paid_bonus_phrase() -> String:
	return ""


## [method describe] with the timing keyword in front ("Once: draw 1 card").
func rules_text() -> String:
	return _with_timing(describe())


## [method describe] for an effect on a card whose INHERIT target is [param inherited] (a Sweep card passes
## [code]OPPONENT_ALL[/code], so its text says it hits every enemy). The default ignores it.
func describe_for(_inherited: Targeting.Rule) -> String:
	return describe()


## [method describe_for] with the timing keyword in front.
func rules_text_for(inherited: Targeting.Rule) -> String:
	return _with_timing(describe_for(inherited))


## [method rules_text] with the live numbers of the combat filled in. [param info] holds "moonlight" (the witch's
## Moonlight pool, for the spend gate), "living_enemies", "hand_others" and "position" (the card's place in the sequence if played now, 1 = first), as
## [method CombatEngine.live_info] builds it, and optionally "inherited_target" (see [method describe_for]). The
## default is the plain rules text.
func live_text(info: Dictionary) -> String:
	return rules_text_for(int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule)


## The arithmetic behind [method live_text] ("(4 + 2 per card) x 3 enemies = 27"), shown in the card's tooltip. Empty
## when there is nothing live to explain.
func live_formula(_info: Dictionary) -> String:
	return ""


func _with_timing(text: String) -> String:
	if text.is_empty():
		return text
	match timing:
		Timing.ONCE:
			return "Once: " + text
		Timing.AFTERIMAGE:
			return "Afterimage: " + text
	return text


## Player-facing phrase for a counter bonus, for example " +2 per card in the sequence".
static func counter_phrase(counter: Counter, amount: int) -> String:
	match counter:
		Counter.SEQUENCE_CARD:
			return " +%d per card in the sequence" % amount
		Counter.SLEEPING_ENEMY:
			return " +%d per sleeping enemy" % amount
		Counter.CHARMED_ENEMY:
			return " +%d per charmed enemy" % amount
		Counter.MOONLIGHT:
			return " +%d per Moonlight" % amount
		Counter.LIVING_ENEMY:
			return " +%d per living enemy" % amount
		Counter.SEQUENCE_POSITION:
			return " +%d per position in the sequence" % amount
		Counter.SPENT:
			return " +%d per Moonlight spent" % amount
		Counter.HAND_OTHER:
			return " +%d per other card in your hand" % amount
	return ""
