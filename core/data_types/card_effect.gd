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
}

## Who this effect hits. [code]INHERIT[/code] uses the card's / action's rule.
@export var target: Targeting.Rule = Targeting.Rule.INHERIT
## When the effect happens along the replays (Always, Once = first resolution only, Afterimage = replays only).
@export var timing: Timing = Timing.ALWAYS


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


## Whether the effect happens on this resolution ([param replay] = the entry already resolved before).
func happens(replay: bool) -> bool:
	match timing:
		Timing.ONCE:
			return not replay
		Timing.AFTERIMAGE:
			return replay
	return true


## [method describe] with the timing keyword in front ("Once: draw 1 card").
func rules_text() -> String:
	var text: String = describe()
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
	return ""
