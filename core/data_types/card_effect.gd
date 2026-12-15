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
	MOONLIGHT, ## The witch's Moonlight right now (read live).
	LIVING_ENEMY, ## Living enemies right now (the target included).
	SEQUENCE_POSITION, ## This card's position in the sequence (1 = first).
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
## Moonlight), "living_enemies" and "position" (the card's place in the sequence if played now, 1 = first), as
## [method CombatEngine.live_info] builds it, and optionally "inherited_target" (see [method describe_for]). The
## default is the plain rules text.
func live_text(info: Dictionary) -> String:
	return rules_text_for(int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule)


## The arithmetic behind [method live_text] ("(4 + 5 Moonlight) x 3 enemies = 27"), shown in the card's tooltip. Empty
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
	return ""
