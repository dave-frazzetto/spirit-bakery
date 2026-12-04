class_name PlayTimelineAction
extends BeatAction
## Plays a Dialogic timeline by name (`features/dialogue/timelines/<timeline>.dtl`) and waits for it to end.

## Timeline name, for example &"obi_defeat".
@export var timeline: StringName = &""


func run(director: BeatRunner) -> void:
	if timeline == &"":
		return
	await director.play_timeline(timeline)


func describe() -> String:
	return "play %s" % timeline
