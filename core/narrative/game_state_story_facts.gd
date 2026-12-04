class_name GameStateStoryFacts
extends StoryFacts
## [StoryFacts] over the GameState story flags (saved with the game). The run-scoped records stay in memory.


func get_flag(flag: StringName) -> bool:
	return GameState.get_flag(flag)


func set_flag(flag: StringName) -> void:
	GameState.set_flag(flag)
