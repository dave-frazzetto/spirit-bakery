@abstract
class_name CardEffect
extends Resource
## Base class of every effect in the effect library.
##
## Cards and enemy actions only LIST effects with values; they hold no code.
## Each concrete effect is one small script in `features/combat/effects/` that
## extends this class and overrides [method apply] and [method describe].
## Player and enemy effects use identical logic.

## Who this effect hits. [code]INHERIT[/code] uses the card's / action's rule.
@export var target: Targeting.Rule = Targeting.Rule.INHERIT


## Applies the effect. [param ctx] is the combat effect context provided by the
## combat feature (an `EffectContext`); it is typed as Object here so the core
## data types do not depend on the combat module.
@abstract func apply(ctx: Object) -> void


## Short human readable text used to build card / intent descriptions.
func describe() -> String:
	return ""
