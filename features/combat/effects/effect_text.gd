class_name EffectText
extends RefCounted
## Helpers for effect `describe()` texts.


## Trailing target phrase for rules text, for example " to all enemies". Empty for the default target.
static func target_phrase(rule: Targeting.Rule) -> String:
	match rule:
		Targeting.Rule.OPPONENT_FRONT:
			return " to the front enemy"
		Targeting.Rule.OPPONENT_SECOND:
			return " to the next enemy"
		Targeting.Rule.OPPONENT_BACK:
			return " to the back enemy"
		Targeting.Rule.OPPONENT_ALL:
			return " to all enemies"
		Targeting.Rule.OPPONENT_BEHIND_FRONT:
			return " to all enemies behind the front"
		Targeting.Rule.ALLY_MOST_DAMAGED:
			return " to the most damaged ally"
		Targeting.Rule.ALLY_ALL:
			return " to all allies"
		Targeting.Rule.ALLY_FRONT:
			return " to the ally in front"
	return ""


static func cast(ctx: Object) -> EffectContext:
	return ctx as EffectContext
