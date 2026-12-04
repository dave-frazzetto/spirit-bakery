class_name FlagCondition
extends BeatCondition
## Met when a story flag ([code]GameState.story_flags[/code]) has the [member expected] value. A flag never set
## counts as false.

## The story flag, for example &"intro_seen".
@export var flag: StringName = &""
## The value the flag must have.
@export var expected: bool = true


func is_met(_context: Dictionary, facts: StoryFacts) -> bool:
	return facts.get_flag(flag) == expected
