@abstract
class_name BeatCondition
extends Resource
## Base class of a [StoryBeat]'s conditions: the beat is eligible only when every condition is met.
##
## One small script per kind (like [CardEffect]): [FlagCondition], [ContextCondition]. A condition only reads; it
## never changes the context, the facts or itself. The number of conditions is the beat's specificity
## (see [BeatSelector]).


## True when the condition holds for a trigger's [param context] (see [StoryTriggers] for the keys) and the
## story [param facts].
@abstract func is_met(context: Dictionary, facts: StoryFacts) -> bool
