extends Node
## DialogueManager autoload: the only entry point for in-game narrative (SDD 6.1).
##
## Scenes call a timeline by NAME, never by path and never Dialogic directly:
## [codeblock]
## await DialogueManager.play(&"obi_bakery_nudge")
## [/codeblock]
## Timelines live in `features/dialogue/timelines/<name>.dtl`, one file each,
## named after where they play. Writers edit them without touching code.
##
## Dialogic shows its layout on its own canvas layer on top of the current scene;
## its full-screen input catcher swallows mouse clicks, so the scene underneath
## stays loaded and its input pauses while dialogue plays.

signal timeline_started(timeline: StringName)
signal timeline_finished(timeline: StringName)

const TIMELINE_DIR := "res://features/dialogue/timelines/"

## When true, play() finishes immediately without showing anything (automated tests).
var skip_all: bool = false

var _current: StringName = &""


func is_playing() -> bool:
	return _current != &""


func timeline_path(timeline: StringName) -> String:
	return TIMELINE_DIR + String(timeline) + ".dtl"


func has_timeline(timeline: StringName) -> bool:
	return ResourceLoader.exists(timeline_path(timeline))


## Plays [param timeline] and returns when it has ended. Safe to await.
## A missing timeline logs an error and returns immediately (never soft-locks).
## Callers must not switch scenes while awaiting; if they might be freed, check
## [code]is_instance_valid(self)[/code] / [code]is_inside_tree()[/code] after the await.
func play(timeline: StringName) -> void:
	if is_playing():
		push_warning("DialogueManager: '%s' requested while '%s' is playing; ending the current one" % [timeline, _current])
		skip()
	_current = timeline
	timeline_started.emit(timeline)
	EventBus.dialogue_started.emit(timeline)
	if skip_all or not has_timeline(timeline):
		if not skip_all:
			push_error("DialogueManager: missing timeline '%s'" % timeline_path(timeline))
		await get_tree().process_frame
	else:
		var layout: Node = Dialogic.start(timeline_path(timeline))
		if layout == null and Dialogic.current_timeline == null:
			push_error("DialogueManager: Dialogic could not start '%s'" % timeline)
			await get_tree().process_frame
		else:
			await Dialogic.timeline_ended
	_finish(timeline)


## Ends the current timeline immediately (skip button, tests).
func skip() -> void:
	if not is_playing():
		return
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)


func _finish(timeline: StringName) -> void:
	if _current == timeline:
		_current = &""
	timeline_finished.emit(timeline)
	EventBus.dialogue_finished.emit(timeline)
