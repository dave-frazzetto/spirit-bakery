class_name SetFlagAction
extends BeatAction
## Sets a story flag ([code]GameState.story_flags[/code]) to true.

## The story flag to set.
@export var flag: StringName = &""


func run(director: BeatRunner) -> void:
	if flag != &"":
		director.set_story_flag(flag)


func is_immediate() -> bool:
	return true


func describe() -> String:
	return "set flag %s" % flag
