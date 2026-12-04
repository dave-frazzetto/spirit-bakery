@abstract
class_name BeatRunner
extends Node
## What a [BeatAction] can ask of whoever plays it: the [code]StoryDirector[/code] autoload in the game, a fake in
## tests. Keeps the action scripts free of autoload names.


## Plays a dialogue timeline by name and returns when it ends.
@abstract func play_timeline(timeline: StringName) -> void


## Fades the black overlay to black ([param to_black]) or back, over [param seconds] (0 = cut), and returns when done.
@abstract func fade(to_black: bool, seconds: float) -> void


## Returns after [param seconds].
@abstract func wait(seconds: float) -> void


## Sets a story flag.
@abstract func set_story_flag(flag: StringName) -> void
