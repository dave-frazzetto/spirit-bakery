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
	AFTERIMAGE, ## Only on replays (never the first time): rewards placing the card early in the sequence.
}

## Something an effect can count for a bonus ("+2 per card in the sequence").
enum Counter {
	NONE = 0, ## No bonus.
	SEQUENCE_CARD = 1, ## Player cards in the sequence right now (this one included).
	SLEEPING_ENEMY = 2, ## Living enemies that are asleep.
	TEMPTED_ENEMY = 3, ## Living enemies that are tempted.
	# 4 was MOONLIGHT and 7 SPENT: nothing reads the Moonlight meter (PRD new-moonlight-meter FR-8). The numbers stay fixed
	# because the .tres files store them.
	LIVING_ENEMY = 5, ## Living enemies right now (the target included).
	SEQUENCE_POSITION = 6, ## This card's position in the sequence (1 = first).
	HAND_OTHER = 8, ## Other cards in the hand when this card was played (the card itself is out of it), a snapshot.
	BLOCK = 9, ## The block the card's owner has right now.
	HITS_STOPPED = 10, ## Enemy hits the witch's block or shield stopped, even partly, since her last turn ended.
}

## What an effect may wait for ([member when]), checked each time it resolves (ADR
## card-effects-carry-one-condition-with-an-optional-better-number).
enum Condition {
	ALWAYS = 0, ## No condition.
	SEQUENCE_AT_LEAST = 1, ## The sequence holds [member value] player cards or more (this one included).
	BLOCK_AT_LEAST = 2, ## The card's owner has [member value] block or more.
	# 3 was SPENT_AT_LEAST and 6 NO_MOONLIGHT: no condition reads the Moonlight meter (PRD new-moonlight-meter FR-8).
	ANY_TEMPTED = 4, ## Some living enemy is tempted.
	HALF_HEALTH = 5, ## The card's owner is at half of her max health or less.
	KILLED = 7, ## A hit of this card defeated an enemy on this resolution.
	INTENT_AT_MOST = 8, ## The aimed enemy's next action deals [member value] damage or less (0 when it does not attack).
	INTENT_ABOVE = 9, ## The aimed enemy's next action deals more than [member value] damage.
}

## Who this effect hits. [code]INHERIT[/code] uses the card's / action's rule.
@export var target: Targeting.Rule = Targeting.Rule.INHERIT
## When the effect happens along the replays (Always, or Afterimage = replays only). There is no
## "once" timing: a strong repeat is paid for with Moonlight (ADR no-once-effects-on-cards).
@export var timing: Timing = Timing.ALWAYS
## Moonlight meter: the effect happens only when the card's spend gate ([SpendMoonlightEffect]) lit its entry (it pays
## once, when the card is played, and a lit entry fires it on every replay; ACTIVATE shape: "Spend 2: Draw 2 cards"). Put
## it after its gate in the card's effect list.
@export var if_paid: bool = false
## The other side of [member if_paid]: the effect happens only when the spend gate did NOT pay ("Inflict 3 Haunt. Spend
## 2 Fear: inflict 5 instead"). Put it after its gate in the card's effect list, before the paid effect.
@export var unless_paid: bool = false
## Moonlight meter: added to the effect's own number (damage per hit, block, Shield, cards...) while the entry is lit
## (EMPOWER shape: "Deal 4. Spend 2: +4 damage"). 0 = none.
@export_range(0, 999, 1, "or_greater") var paid_bonus: int = 0
## The condition. When it fails the effect does not happen, unless [member instead] gives a better number: then the
## effect always happens and the condition only picks the number.
@export var when: Condition = Condition.ALWAYS
## The number the condition compares with ("5 or more block"). Ignored by conditions without a number.
@export_range(0, 999, 1, "or_greater") var value: int = 0
## With a condition: the effect's own number becomes this one while the condition holds ("Gain 1 block. With 5+
## block, gain 4 instead"). 0 = the effect simply waits for the condition. Works on effects with an
## [method instead_phrase] (damage, block, Recoil).
@export_range(0, 999, 1, "or_greater") var instead: int = 0


## Applies the effect. [param ctx] is the combat effect context provided by the
## combat feature (an `EffectContext`); it is typed as Object here so the core
## data types do not depend on the combat module.
@abstract func apply(ctx: Object) -> void


## This effect for a stronger version of its owner ([EnemyVariantData]): damage and block in percent of this one's.
## Effects that neither hit nor give block return themselves; the others return a changed copy and never touch this
## shared file.
func strengthened(_damage_percent: int, _block_percent: int) -> CardEffect:
	return self


## [param number] at [param percent], rounded; what was above 0 stays at least 1.
static func scaled(number: int, percent: int) -> int:
	return maxi(1, roundi(number * percent / 100.0)) if number > 0 else number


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


## Whether the effect hurts the other side (damage or halving aimed at opponents): the card's colour reads it
## ([method CardKindPalette.colors_of]). [param inherited] is the card's own target rule.
func hurts_opponents(inherited: Targeting.Rule) -> bool:
	return deals_damage() and not _aims_at_own_side(inherited)


## Whether the effect protects its owner's side (block, Shield, Recoil): the card's colour reads it.
func protects(_inherited: Targeting.Rule) -> bool:
	return false


## Whether the effect is a utility effect for the card's colour ([method CardKindPalette.role_of]): anything that does
## something for its owner without hurting the other side ([method hurts_opponents]), protecting its own
## ([method protects]) or dealing damage at all (draw, mana, Echo, made cards, discounts, statuses on enemies or on the
## witch such as Tempt, Sleep, Craving, Cleanse, stripping a Shield). Drawbacks (losing block) and the spend gate
## itself say no.
func is_utility(inherited: Targeting.Rule) -> bool:
	return not deals_damage() and not hurts_opponents(inherited) and not protects(inherited)


## Whether the effect's target rule (or [param inherited] when it inherits) picks the owner or its allies.
func _aims_at_own_side(inherited: Targeting.Rule) -> bool:
	var rule: Targeting.Rule = inherited if target == Targeting.Rule.INHERIT else target
	return rule == Targeting.Rule.SELF or rule == Targeting.Rule.ALLY_MOST_DAMAGED or rule == Targeting.Rule.ALLY_ALL


## Whether the effect happens on this resolution ([param replay] = the entry already resolved before).
func happens(replay: bool) -> bool:
	return replay or timing != Timing.AFTERIMAGE


## Whether [member when] holds, read from [param info]: the facts [method EffectContext.facts] gives while the card resolves
## and [method CombatEngine.live_info] gives for the live text (one rule for both). A fact that is missing (a card outside a
## fight) never holds.
func condition_met(info: Dictionary) -> bool:
	match when:
		Condition.ALWAYS:
			return true
		Condition.SEQUENCE_AT_LEAST:
			return int(info.get("position", 0)) >= value and info.has("position")
		Condition.BLOCK_AT_LEAST:
			return int(info.get("block", -1)) >= value
		Condition.ANY_TEMPTED:
			return int(info.get("tempted", 0)) > 0
		Condition.HALF_HEALTH:
			return bool(info.get("half_health", false))
		Condition.KILLED:
			return bool(info.get("killed", false))
		Condition.INTENT_AT_MOST:
			return info.has("intent") and int(info["intent"]) <= value
		Condition.INTENT_ABOVE:
			return info.has("intent") and int(info["intent"]) > value
	return false


## Whether the condition only swaps the number ([member instead]) instead of deciding if the effect happens.
func swaps_number() -> bool:
	return when != Condition.ALWAYS and instead > 0 and not instead_phrase().is_empty()


## Whether the condition lets the effect happen now: always for one that only swaps its number.
func condition_allows(info: Dictionary) -> bool:
	return swaps_number() or condition_met(info)


## [param base] (the effect's own number), or [member instead] while the condition holds.
func number_for(base: int, info: Dictionary) -> int:
	return instead if swaps_number() and condition_met(info) else base


## "deal 7 instead": what the effect does with [member instead]. Empty for effects that cannot swap their number.
func instead_phrase() -> String:
	return ""


## "With 5+ block", "If an enemy is Tempted": the opening of a conditional sentence.
func condition_phrase() -> String:
	match when:
		Condition.SEQUENCE_AT_LEAST:
			return "With %d+ cards in the sequence" % value
		Condition.BLOCK_AT_LEAST:
			return "With %d+ block" % value
		Condition.ANY_TEMPTED:
			return "If an enemy is Tempted"
		Condition.HALF_HEALTH:
			return "At half health or less"
		Condition.KILLED:
			return "If it defeats an enemy"
		Condition.INTENT_AT_MOST:
			return "If the enemy's attack is %d or less" % value
		Condition.INTENT_ABOVE:
			return "If the enemy's attack is above %d" % value
	return ""


## [param text] with the condition written out. A swapped number that holds in [param info] needs no words: the text
## already shows the better number.
func _with_condition(text: String, info: Dictionary = {}) -> String:
	if when == Condition.ALWAYS or text.is_empty():
		return text
	if swaps_number():
		return text if condition_met(info) else "%s. %s, %s" % [text, condition_phrase(), instead_phrase()]
	return "%s, %s" % [condition_phrase(), _lower_first(text)]


## Whether this effect happens exactly when [param other], the one before it, does not (Puppy Eyes): its text then starts with
## "Otherwise".
func is_otherwise_of(other: CardEffect) -> bool:
	return other != null and other.when == Condition.INTENT_AT_MOST and when == Condition.INTENT_ABOVE \
			and other.value == value and not other.swaps_number() and not swaps_number()


## A sentence continued in lower case; the keywords "Tempt" / "Tempted" keep their capital.
static func _lower_first(text: String) -> String:
	if text.begins_with("Tempt"):
		return text
	return text.substr(0, 1).to_lower() + text.substr(1)


## Player-facing text of this effect when it sits in a card's spend clause ("Spend 2: ...") as an [member if_paid]
## effect. [param prior] is the effect before it in the list (null for none), for effects that repeat it ("hit once more").
## Capitalised like a sentence; the default is the effect's own text.
func describe_paid(inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	var text: String = describe_for(inherited)
	return _with_condition(text.substr(0, 1).to_upper() + text.substr(1))


## [method describe_paid] with the live numbers of [param info], used while the spend clause is lit (an effect whose paid
## text changes with the fight, like Moonfall's damage per card in the sequence). The default is the plain paid text.
func describe_paid_live(inherited: Targeting.Rule, prior: CardEffect, _info: Dictionary) -> String:
	return describe_paid(inherited, prior)


## The "+N damage" style phrase this effect adds to the spend clause for its [member paid_bonus] (a hit also for its
## [member DamageEffect.paid_growth]). Empty by default and for an effect the clause does not change.
func paid_bonus_phrase() -> String:
	return ""


## [method describe] with the timing keyword in front ("Afterimage: draw 1 card").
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
## Moonlight meter, for the spend gate), "living_enemies", "hand_others" and "position" (the card's place in the sequence if played now, 1 = first), as
## [method CombatEngine.live_info] builds it, and optionally "inherited_target" (see [method describe_for]). The
## default is the plain rules text.
func live_text(info: Dictionary) -> String:
	return rules_text_for(int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule)


## The arithmetic behind [method live_text] ("(4 + 2 per card) x 3 enemies = 27"), shown in the card's tooltip. Empty
## when there is nothing live to explain.
func live_formula(_info: Dictionary) -> String:
	return ""


## [param text] with its condition ([method _with_condition]) and the timing keyword.
func _with_timing(text: String, info: Dictionary = {}) -> String:
	text = _with_condition(text, info)
	if text.is_empty() or timing != Timing.AFTERIMAGE:
		return text
	return "Afterimage: " + text


## Player-facing phrase for a counter bonus, for example ", +2 per card in the sequence".
static func counter_phrase(counter: Counter, amount: int) -> String:
	var per: String = per_phrase(counter)
	return ", +%d%s" % [amount, per] if not per.is_empty() else ""


## Player-facing phrase for a counter a number is multiplied by, for example " per card in the sequence".
static func per_phrase(counter: Counter) -> String:
	match counter:
		Counter.SEQUENCE_CARD:
			return " per card in the sequence"
		Counter.SLEEPING_ENEMY:
			return " per sleeping enemy"
		Counter.TEMPTED_ENEMY:
			return " per Tempted enemy"
		Counter.LIVING_ENEMY:
			return " per living enemy"
		Counter.SEQUENCE_POSITION:
			return " per position in the sequence"
		Counter.HAND_OTHER:
			return " per other card in your hand"
		Counter.BLOCK:
			return " per block"
		Counter.HITS_STOPPED:
			return " per hit you stopped last turn"
	return ""
