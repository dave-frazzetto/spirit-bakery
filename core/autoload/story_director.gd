extends BeatRunner
## StoryDirector autoload: plays the story beats a gameplay moment selects (ADR
## `story-beats-selected-from-data-by-a-story-director`, designer guide `data/story/README.md`).
##
## Hosts announce a moment and wait for its narrative, never naming a timeline:
## [codeblock]
## await StoryDirector.fire(StoryTriggers.FIGHT_LOST, context)
## [/codeblock]
## The director picks the matching [StoryBeat]s of `data/story` with the node-free [BeatSelector] and plays their
## actions in order. [method fire] returns when they are done, at once (still awaitable) when none match.
##
## Rules:
## - Once records are set when a beat STARTS: SAVE scope as a GameState story flag, RUN scope in a set cleared on
##   [signal EventBus.run_started].
## - A fire that arrives while beats are playing is queued and played after them (first in, first out).
## - Except a fire whose beats only set flags: it plays before [method fire] returns, never queued, so a host may
##   announce a moment and leave the scene at once (abandoning a run, right after [method cancel]).
## - [method cancel] ends the playing dialogue and drops the queue (the prologue's Skip button).
## - It emits [signal EventBus.story_beat_started] / [signal EventBus.story_beat_finished].
## - It owns a black fade overlay ([constant FADE_LAYER]: above the game UI, below the dialogue, whose Dialogic
##   style sits on canvas layer 20) for [FadeAction]; the overlay is cleared when the scene changes.
## - It never pauses the game: hosts keep their own state (input blockers, DIALOGUE states) around the await.
##
## Why an autoload: beats fire from several features (dungeon, combat, perks, bakery, Pastry Time) and must queue
## against each other and outlive scene switches, like [code]DialogueManager[/code], which it drives.

## A fade or wait ended (or was cut short by cancel / a scene change).
signal _step_settled

## Canvas layer of the fade overlay: above every scene's UI (layers 0-1), below the dialogue (20) and the
## prologue's flashback and Skip layers (50).
const FADE_LAYER := 15
## The flood of light of [method teleport].
const TELEPORT_COLOR := Color(0.55, 0.8, 1.0)

## Tests: fades cut and waits are skipped. Timelines follow [member skip_all].
var instant: bool = false
## Tests: dialogue finishes at once. The same switch as [code]DialogueManager.skip_all[/code]; also makes
## fades and waits instant.
var skip_all: bool:
	get:
		return DialogueManager.skip_all
	set(value):
		DialogueManager.skip_all = value
## The beat library (every [StoryBeat] in `data/story`). Tests may replace it.
var beats: Array[StoryBeat] = []
## Story flags and run records the beats read and write.
var facts: StoryFacts = GameStateStoryFacts.new()

var _queue: Array[_Fire] = []
var _pumping: bool = false
## Bumped by cancel(): the playing beat stops at its next action.
var _generation: int = 0
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _step_tween: Tween


## One fire() waiting to play.
class _Fire:
	extends RefCounted
	signal done
	var trigger: StringName
	var context: Dictionary
	var finished: bool = false

	func _init(fire_trigger: StringName, fire_context: Dictionary) -> void:
		trigger = fire_trigger
		context = fire_context

	func finish() -> void:
		if finished:
			return
		finished = true
		done.emit()


func _ready() -> void:
	beats = StoryBeatLibrary.load_beats()
	_build_fade_overlay()
	EventBus.run_started.connect(clear_run_records)
	EventBus.scene_changed.connect(_on_scene_changed)


## Leaving for the main menu (the game menu works during a dialogue) ends the dialogue of the scene that is gone: it
## would stay open over the menu. Between other scenes a beat may go on.
func _on_scene_changed(scene_id: StringName) -> void:
	clear_fade()
	if scene_id == &"main_menu":
		cancel()


#region Firing
## Plays the beats [param trigger] selects with [param context] (keys in [StoryTriggers]) and returns when they are
## done. Queued behind beats already playing. Returns at once when nothing matches.
func fire(trigger: StringName, context: Dictionary = {}) -> void:
	if not StoryTriggers.ALL.has(trigger):
		push_warning("StoryDirector: unknown trigger '%s' (add it to StoryTriggers)" % trigger)
	# Nothing to play: return at once instead of waiting behind other beats, so one stuck beat can never
	# hold up hosts whose trigger plays nothing.
	var chosen: Array[StoryBeat] = select(trigger, context)
	if chosen.is_empty():
		return
	var request := _Fire.new(trigger, context.duplicate())
	if chosen.all(func(beat: StoryBeat) -> bool: return beat.is_immediate()):
		# Nothing in it waits: the flags are set when this call returns, whatever the queue is doing.
		await _play(request)
		return
	_queue.append(request)
	if not _pumping:
		_pump()
	if not request.finished:
		await request.done


## The beats [param trigger] would play now with [param context] (nothing is recorded or played).
func select(trigger: StringName, context: Dictionary = {}) -> Array[StoryBeat]:
	return BeatSelector.select(trigger, context, beats, facts)


## True while beats are playing or queued.
func is_busy() -> bool:
	return _pumping


## Ends the playing dialogue and drops every queued fire (their callers resume). The playing beat runs no further
## action; a fade in progress stays where it is.
func cancel() -> void:
	_generation += 1
	var dropped: Array[_Fire] = _queue.duplicate()
	_queue.clear()
	for request: _Fire in dropped:
		request.finish()
	DialogueManager.skip()
	_settle_step()


## Fades and waits are instant (tests: [member instant] or [member skip_all]).
func is_instant() -> bool:
	return instant or skip_all


## Forgets the run-scoped once records (on every [signal EventBus.run_started]; tests).
func clear_run_records() -> void:
	facts.clear_run_records()


func _pump() -> void:
	_pumping = true
	while not _queue.is_empty():
		var request: _Fire = _queue.pop_front()
		await _play(request)
		request.finish()
	_pumping = false


func _play(request: _Fire) -> void:
	var generation: int = _generation
	for beat: StoryBeat in select(request.trigger, request.context):
		if generation != _generation:
			return
		BeatSelector.record_once(beat, request.context, facts)
		EventBus.story_beat_started.emit(beat.id)
		for action: BeatAction in beat.actions:
			if action == null:
				continue
			if is_instant():
				await action.run_instant(self)
			else:
				await action.run(self)
			if generation != _generation:
				break
		EventBus.story_beat_finished.emit(beat.id)
#endregion


#region BeatRunner
func play_timeline(timeline: StringName) -> void:
	await DialogueManager.play(timeline)


func fade(to_black: bool, seconds: float) -> void:
	_kill_step_tween()
	var target: float = 1.0 if to_black else 0.0
	_fade_rect.visible = true
	if seconds <= 0.0 or is_instant():
		_set_fade_alpha(target)
		return
	_step_tween = create_tween()
	_step_tween.tween_property(_fade_rect, ^"modulate:a", target, seconds)
	_step_tween.finished.connect(_on_fade_tween_finished.bind(target))
	await _step_settled


func teleport(seconds: float) -> void:
	if is_instant():
		EventBus.story_teleported.emit()
		return
	_kill_step_tween()
	_fade_rect.color = TELEPORT_COLOR
	_set_fade_alpha(0.0)
	_fade_rect.visible = true
	_step_tween = create_tween()
	_step_tween.tween_property(_fade_rect, ^"modulate:a", 1.0, seconds * 0.6)
	_step_tween.tween_callback(EventBus.story_teleported.emit)
	_step_tween.tween_interval(seconds * 0.15)
	_step_tween.tween_property(_fade_rect, ^"color", Color.BLACK, seconds * 0.25)
	_step_tween.finished.connect(_settle_step)
	await _step_settled
	_fade_rect.color = Color.BLACK


func wait(seconds: float) -> void:
	if seconds <= 0.0 or is_instant():
		return
	_kill_step_tween()
	_step_tween = create_tween()
	_step_tween.tween_interval(seconds)
	_step_tween.finished.connect(_settle_step)
	await _step_settled


func set_story_flag(flag: StringName) -> void:
	facts.set_flag(flag)
#endregion


#region Fade overlay
## The overlay is fully black (a host may hand over to its own black without a flash).
func is_faded_to_black() -> bool:
	return _fade_rect.visible and _fade_rect.modulate.a >= 1.0


## Removes the fade at once (called on every scene change).
func clear_fade() -> void:
	_kill_step_tween()
	_fade_rect.color = Color.BLACK
	_set_fade_alpha(0.0)
	_settle_step()


func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FadeLayer"
	_fade_layer.layer = FADE_LAYER
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeBlack"
	_fade_rect.color = Color.BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)
	_set_fade_alpha(0.0)


func _set_fade_alpha(alpha: float) -> void:
	_fade_rect.modulate.a = alpha
	_fade_rect.visible = alpha > 0.0


func _on_fade_tween_finished(target: float) -> void:
	_set_fade_alpha(target)
	_settle_step()


func _kill_step_tween() -> void:
	if _step_tween != null and _step_tween.is_valid():
		_step_tween.kill()
	_step_tween = null


func _settle_step() -> void:
	_kill_step_tween()
	_step_settled.emit()
#endregion
