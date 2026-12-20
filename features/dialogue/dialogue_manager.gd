extends Node
## DialogueManager autoload: plays a Dialogic timeline by name (SDD 6.1); the only wrapper around Dialogic.
##
## Gameplay code does not call it: triggered narrative is a story beat in `data/story`, played by the
## StoryDirector autoload ([code]await StoryDirector.fire(StoryTriggers.X, context)[/code]), which calls
## [code]DialogueManager.play(&"name")[/code]. Only the intro scene plays its own timeline directly.
## Timelines live in `features/dialogue/timelines/<name>.dtl`, one file each,
## named after where they play. Writers edit them without touching code.
##
## Dialogic shows its layout on its own canvas layer (20, set in the style's base layer: above every scene's UI
## and the StoryDirector's fade at 15, below the prologue / intro Skip layers at 50) on top of the current scene;
## its full-screen input catcher swallows mouse clicks, so the scene underneath
## stays loaded and its input pauses while dialogue plays.
##
## Writers stress words in a line with [code]*italic*[/code] and [code]**bold**[/code] ([method emphasis_to_bbcode]).

signal timeline_started(timeline: StringName)
signal timeline_finished(timeline: StringName)

## Frames play() waits for a timeline it is replacing to end before starting anyway.
const MAX_END_WAIT_FRAMES := 60
const TIMELINE_DIR := "res://features/dialogue/timelines/"
## Dialogic style (visual-novel layout): wide text bar at the bottom, portraits at the sides.
const STYLE_PATH := "res://features/dialogue/styles/spirit_vn_style.tres"

## When true, play() finishes immediately without showing anything (automated tests).
var skip_all: bool = false

var _current: StringName = &""
## Files kept in memory by [method preload_assets].
var _kept: Array[Resource] = []


func _ready() -> void:
	# Make our style Dialogic's default one without editing project.godot. Dialogic
	# switches back to the default style between lines, so it must BE the default.
	ProjectSettings.set_setting("dialogic/layout/default_style", STYLE_PATH)


func is_playing() -> bool:
	return _current != &""


func timeline_path(timeline: StringName) -> String:
	return TIMELINE_DIR + String(timeline) + ".dtl"


func has_timeline(timeline: StringName) -> bool:
	return ResourceLoader.exists(timeline_path(timeline))


## Loads the layout, the characters and every line now and keeps them, so the first dialogue does not stop the game.
func preload_assets() -> void:
	if not _kept.is_empty():
		return
	_kept.append(load(STYLE_PATH))
	for setting: String in ["dialogic/directories/dch_directory", "dialogic/directories/dtl_directory"]:
		var files: Dictionary = ProjectSettings.get_setting(setting, {})
		for path: String in files.values():
			_kept.append(load(path))


## Plays [param timeline] and returns when it has ended. Safe to await.
## A missing timeline logs an error and returns immediately (never soft-locks).
## Callers must not switch scenes while awaiting; if they might be freed, check
## [code]is_instance_valid(self)[/code] / [code]is_inside_tree()[/code] after the await.
func play(timeline: StringName) -> void:
	if is_playing():
		# In skip_all mode a "playing" timeline lasts one frame, so overlap is expected.
		if not skip_all:
			push_warning("DialogueManager: '%s' requested while '%s' is playing; ending the current one" % [timeline, _current])
		skip()
		# Dialogic ends a timeline asynchronously; starting before that completes
		# would let the old timeline's end signal cut the new one short.
		var waited: int = 0
		while is_playing() and waited < MAX_END_WAIT_FRAMES:
			await get_tree().process_frame
			waited += 1
	_current = timeline
	_install_emphasis()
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


## A writer's [code]*word*[/code] as italic and [code]**word**[/code] as bold BBCode; a lone asterisk stays as it is.
static func emphasis_to_bbcode(text: String) -> String:
	var bold := RegEx.create_from_string("\\*\\*(\\S(?:.*?\\S)?)\\*\\*")
	var italic := RegEx.create_from_string("\\*([^\\s*](?:[^*]*[^\\s*])?)\\*")
	return italic.sub(bold.sub(text, "[b]$1[/b]", true), "[i]$1[/i]", true)


## Adds the emphasis step to the ones Dialogic runs on every line, before its own text effects (order 50), which count
## characters.
func _install_emphasis() -> void:
	var dialogic_text: Node = Dialogic.Text
	for modifier: Dictionary in dialogic_text.text_modifiers:
		if modifier["method"] == Callable(DialogueManager, &"emphasis_to_bbcode"):
			return
	dialogic_text.text_modifiers.append({
		"method": Callable(DialogueManager, &"emphasis_to_bbcode"),
		"type": dialogic_text.ParserModes.TEXT_ONLY,
		"order": 40,
	})
	dialogic_text.parse_stack.clear()


func _finish(timeline: StringName) -> void:
	if _current == timeline:
		_current = &""
	timeline_finished.emit(timeline)
	EventBus.dialogue_finished.emit(timeline)
