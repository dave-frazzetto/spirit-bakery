class_name PastryTimeScene
extends Control
## Pastry Time (Night Shift SDD 11.6, 12, 13.5): the flashy title, Obi's dialogue, the warm-up (calibration)
## bars and the scored song, then the meter holds and the result goes to the results screen.
##
## Beat clock: song time comes from the audio playback position (plus the time since the last mix, minus the
## output latency) through [SongClock], never from frame time; the converging lines are drawn from it every frame
## so they meet the cauldron on the beat as heard. The calibration offset shifts only the judgement.
## Music is two sample-aligned stems in one [AudioStreamSynchronized] on one player (backing + main theme), so
## seeking, pausing, the count-in duck and the end fade always treat both together and the clock reads one
## playback position. The main theme is gated by [MelodyGate]: a missed note mutes it until the next note's
## segment and plays the muffled wrong note once.
## Every (re)start of play goes through a count-in of countdown_beats on the song's own beat: the music starts
## that many beats early, softly, and presses before the resume point are ignored (SDD 12.6b).
##
## Pause is the global GameMenu (Esc, its corner button, or losing focus): the song stops when the menu opens
## (EventBus.game_menu_opened) and resumes after a count-in when it closes with Resume; the menu lists
## "Abandon the shift". Fast forward (button or F) ends the shift at once with no score: grade Miss, no bonus.
##
## Test API (no audio needed): payload [constant KEY_INSTANT] skips the intro, dialogue and audio and waits for
## [method finish_instantly]; payload [constant KEY_INSTANT_HIT_FRACTION] (or the static
## [member auto_finish_hit_fraction] for tests that arrive through other scenes) finishes by itself.

signal phase_changed(phase: Phase)

enum Phase { INTRO, DIALOGUE, CALIBRATION, SCORED, HOLD, DONE }

## bool: instant mode (no title, dialogue or audio); call [method finish_instantly].
const KEY_INSTANT := &"instant"
## float 0..1: instant mode that finishes by itself with this fraction of notes hit.
const KEY_INSTANT_HIT_FRACTION := &"instant_hit_fraction"
const RESULTS_SCENE := &"shift_results"
const BAKERY_SCENE := &"bakery"

## Tests that reach this scene through another scene set this to a hit fraction (0..1) so every shift finishes
## instantly; negative = normal play.
static var auto_finish_hit_fraction: float = -1.0

@export var song: SongData = preload("res://data/night_shift/song.tres")
@export var balance: RhythmBalance = preload("res://data/night_shift/rhythm_balance.tres")
## Plan used when the scene runs without a pending shift (F6).
@export var fallback_recipe: RecipeData = preload("res://data/recipes/plain_bun.tres")
## Pastries of [member fallback_recipe] in that plan.
@export_range(1, 99) var fallback_count: int = 3
@export var instant_mode: bool = false
@export_group("Feel")
## Seconds the title stays up after popping in.
@export_range(0.0, 5.0) var title_hold_sec: float = 1.4
## Music volume at the start of a count-in (it fades up to full on the resume beat).
@export_range(-40.0, 0.0) var countdown_duck_db: float = -14.0
@export_range(0.0, 3.0) var end_fade_sec: float = 0.8
@export var tick_frequency_hz: float = 1320.0
@export var hit_text: String = "Hit!"
@export var miss_text: String = "Miss"
@export var warmup_text: String = "Nice!"
@export var hit_color: Color = Color(1.0, 0.85, 0.35)
@export var miss_color: Color = Color(0.75, 0.68, 0.78)
@export var warmup_color: Color = Color(0.65, 0.85, 1.0)
## Label of the game menu's scene action that leaves without baking.
@export var abandon_text: String = "Abandon the shift"

@onready var _music: AudioStreamPlayer = %Music
@onready var _tick: AudioStreamPlayer = %Tick
@onready var _miss_sound: AudioStreamPlayer = %MissSound
@onready var _lanes: NoteLanes = %Lanes
@onready var _cauldron: Cauldron = %Cauldron
@onready var _meter_view: BakingMeterView = %Meter
@onready var _feedback: Label = %Feedback
@onready var _countdown: Label = %Countdown
@onready var _phase_label: Label = %PhaseLabel
@onready var _hint: Label = %Hint
@onready var _title: Control = %Title
@onready var _title_label: Label = %TitleLabel
@onready var _title_cauldron: Cauldron = %TitleCauldron
@onready var _title_glow: GlowFx = %TitleGlow
@onready var _stage: Control = %Stage
@onready var _fast_forward_button: Button = %FastForwardButton

var _phase: Phase = Phase.INTRO
var _plan: ShiftPlan
var _clock: SongClock
var _judge: RhythmJudge
var _calibration: Calibration
var _meter: BakingMeter
var _calibration_count: int = 0
var _instant: bool = false
var _instant_fraction: float = -1.0
var _playing: bool = false
var _paused: bool = false
var _paused_beat: float = 0.0
## Beat where the current count-in ends and presses count again.
var _resume_beat: float = 0.0
var _last_count: int = 0
var _song_time: float = 0.0
var _output_latency: float = 0.0
## Wall-clock reference of the current play segment (fallback when the audio position is unavailable).
var _segment_time: float = 0.0
var _segment_usec: int = 0
## Last raw audio position seen by the clock (re-anchors the fallback only while the audio advances).
var _last_raw_position: float = -1.0
## Runtime stream mixing the backing (stream 0) and the main theme (stream 1); null without a melody stem.
var _stems: AudioStreamSynchronized
## Current linear gain of the main-theme stem (faded toward the gate's target every frame).
var _melody_gain: float = 1.0
## Process frame of the last miss feedback (a burst of misses and stray presses in one frame is one feedback).
var _miss_feedback_frame: int = -1
var _feedback_tween: Tween
var _cauldron_tween: Tween
var _title_tween: Tween


func receive_payload(payload: Dictionary) -> void:
	_instant = bool(payload.get(KEY_INSTANT, false))
	if payload.has(KEY_INSTANT_HIT_FRACTION):
		_instant = true
		_instant_fraction = float(payload[KEY_INSTANT_HIT_FRACTION])


func _exit_tree() -> void:
	SaveScenes.unregister(&"pastry_time", self)


func _ready() -> void:
	_keep_pivot_centred(_cauldron)
	_keep_pivot_centred(_title_cauldron)
	_desktop_hint = _hint.text
	_fast_forward_button.pressed.connect(fast_forward)
	GameMenu.add_scene_action(abandon_text, abandon)
	EventBus.game_menu_opened.connect(_on_game_menu_opened)
	EventBus.game_menu_closed.connect(_on_game_menu_closed)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()
	_plan = GameState.pending_shift
	# A quit mid-song means the shift never happened: Continue lands in the bakery, nothing consumed, no autosave here.
	SaveScenes.register(self, &"pastry_time", func() -> Dictionary: return {}, &"bakery")
	if _plan == null:
		_plan = ShiftPlan.of(fallback_recipe, fallback_count)
	_clock = SongClock.new(song)
	_meter = BakingMeter.new(balance)
	_meter_view.setup(balance)
	_meter_view.set_level(0.0, false)
	_meter.changed.connect(func(level: float) -> void: _meter_view.set_level(level))
	_calibration = Calibration.new(song, balance.min_calibration_presses, balance.max_calibration_offset_ms)
	_judge = RhythmJudge.new(song, balance, GameState.last_calibration_offset_sec)
	_calibration_count = SongClock.calibration_beats(song)
	var beats := PackedFloat32Array()
	for b: int in _calibration_count:
		beats.append(float(b))
	beats.append_array(_judge.note_beats())
	_lanes.setup(beats, _calibration_count, balance.lead_time_beats)
	_lanes.set_beat(-INF)
	_setup_music()
	_tick.stream = TickSound.make(tick_frequency_hz)
	_output_latency = AudioServer.get_output_latency()
	_feedback.modulate.a = 0.0
	_countdown.modulate.a = 0.0
	_phase_label.text = ""
	if instant_mode or _instant or auto_finish_hit_fraction >= 0.0:
		_instant = true
		_title.hide()
		_title_cauldron.animated = false
		if _instant_fraction < 0.0 and auto_finish_hit_fraction >= 0.0:
			_instant_fraction = auto_finish_hit_fraction
		if _instant_fraction >= 0.0:
			finish_instantly.call_deferred(_instant_fraction)
		return
	_run_intro()


## The cauldron does not centre its own pivot: bounces and swings turn around its middle.
func _keep_pivot_centred(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	control.resized.connect(func() -> void: control.pivot_offset = control.size * 0.5)


#region Test API
func get_phase() -> Phase:
	return _phase


func get_plan() -> ShiftPlan:
	return _plan


func is_paused() -> bool:
	return _paused


func is_instant() -> bool:
	return _instant


func get_meter_level() -> float:
	return _meter.level


func get_judge() -> RhythmJudge:
	return _judge


## Ends the shift at once as if [param hit_fraction] of the scored notes were hit (spread evenly over the song),
## builds the result and routes to the results screen. Works headless with no audio.
func finish_instantly(hit_fraction: float = 1.0) -> void:
	if _phase == Phase.DONE:
		return
	_stop_play()
	var level: float = RhythmTiming.meter_after(RhythmTiming.hit_pattern(_judge.note_count(), hit_fraction), balance)
	_meter.level = level
	_meter_view.set_level(level, false)
	_finish()


## Jumps straight into the scored part at [param beat] (count-in first), skipping title, dialogue and warm-up.
## For screenshots and manual testing.
func skip_to_scored(beat: float = -1.0) -> void:
	_title.hide()
	_stage.modulate.a = 1.0
	if _title_tween != null:
		_title_tween.kill()
	_begin_scored()
	var start: float = maxf(SongClock.scored_start_beat(song), beat)
	# Notes before the jump count as already judged (silently), as after a real rewind.
	for i: int in _judge.advance(SongClock.beat_to_time(song, start) - _judge.window_sec() - 0.001 + _judge.offset()):
		_lanes.hide_note(_calibration_count + i)
	_meter.reset()
	_start_from(start)


## Shows [param level] on the meter (screenshots and tests).
func set_meter_level(level: float, animate: bool = false) -> void:
	_meter.level = clampf(level, 0.0, 1.0)
	_meter_view.set_level(_meter.level, animate)
#endregion


#region Flow
func _set_phase(phase: Phase) -> void:
	_phase = phase
	phase_changed.emit(phase)


func _run_intro() -> void:
	_set_phase(Phase.INTRO)
	await _play_title()
	if not is_inside_tree() or _phase != Phase.INTRO:
		return
	_set_phase(Phase.DIALOGUE)
	while DialogueManager.is_playing():
		await DialogueManager.timeline_finished
	# Obi's intro (a touch variant on touch screens) is a story beat.
	await StoryDirector.fire(StoryTriggers.PASTRY_TIME_STARTED, {StoryTriggers.TOUCH: InputMode.is_touch()})
	if not is_inside_tree() or _phase != Phase.DIALOGUE:
		return
	_start_calibration()


## Big, bouncy, glowing "Pastry Time!" with a hot, stirring cauldron (SDD 11.6). Returns when it has gone.
func _play_title() -> void:
	_title.modulate.a = 0.0
	_title.show()
	_stage.modulate.a = 0.0
	# Let the title row lay out before measuring it.
	await get_tree().process_frame
	if not is_inside_tree() or _phase != Phase.INTRO:
		return
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2(0.1, 0.1)
	var content: Rect2 = _title_label.get_rect().merge(_title_cauldron.get_rect())
	_title_glow.fit_around(content.grow_individual(40.0, 0.0, 30.0, 0.0).size,
		content.grow_individual(40.0, 0.0, 30.0, 0.0).position)
	_title_glow.set_look(Color(1.0, 0.75, 0.35), 1.6, 6.0)
	_title_tween = create_tween()
	_title_tween.tween_property(_title, "modulate:a", 1.0, 0.18)
	_title_tween.parallel().tween_property(_title, "scale", Vector2.ONE, 0.75) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(_title_cauldron, "rotation", deg_to_rad(-14.0), 0.25) \
		.set_trans(Tween.TRANS_SINE)
	# Three happy bounces while it holds.
	var bounce: float = title_hold_sec / 6.0
	for i: int in 3:
		_title_tween.tween_property(_title, "scale", Vector2(1.08, 0.94), bounce).set_trans(Tween.TRANS_SINE)
		_title_tween.parallel().tween_property(_title_cauldron, "rotation", deg_to_rad(12.0), bounce)
		_title_tween.tween_property(_title, "scale", Vector2(0.97, 1.05), bounce).set_trans(Tween.TRANS_BACK)
		_title_tween.parallel().tween_property(_title_cauldron, "rotation", deg_to_rad(-12.0), bounce)
	_title_tween.tween_property(_title, "scale", Vector2(1.6, 1.6), 0.3).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	_title_tween.parallel().tween_property(_title, "modulate:a", 0.0, 0.3)
	_title_tween.tween_property(_stage, "modulate:a", 1.0, 0.35)
	await _title_tween.finished
	_title.hide()
	_title_cauldron.animated = false  # the title is gone: stop its per-frame stirring for the song


func _start_calibration() -> void:
	_set_phase(Phase.CALIBRATION)
	_calibration.reset()
	for i: int in _calibration_count:
		_lanes.show_note(i)
	_show_phase_text("Warm-up: %s on the beat" % _press_words())
	_start_from(0.0)


func _begin_scored() -> void:
	var offset: float = _calibration.offset(GameState.last_calibration_offset_sec)
	GameState.last_calibration_offset_sec = offset
	_judge = RhythmJudge.new(song, balance, offset)
	_meter.reset()
	_set_phase(Phase.SCORED)
	var words: String = _press_words()
	_show_phase_text("Bake! %s when the lines meet the cauldron" % (words.left(1).to_upper() + words.substr(1)))


## Plays from [param beat] after a count-in of countdown_beats song beats.
func _start_from(beat: float) -> void:
	_resume_beat = beat
	var start: float = RhythmTiming.countdown_start_beat(beat, balance.countdown_beats)
	var position: float = _clock.seek_beat(start)
	_song_time = SongClock.beat_to_time(song, start)
	_segment_time = _song_time
	_segment_usec = Time.get_ticks_usec()
	_last_raw_position = -1.0
	_last_count = 0
	_paused = false
	_playing = true
	_music.volume_db = countdown_duck_db
	_update_melody(0.0, true)
	_music.play(position)


func _stop_play() -> void:
	_playing = false
	_music.stop()
	_hide_countdown()


func _end_song() -> void:
	_playing = false
	_set_phase(Phase.HOLD)
	for i: int in _judge.advance(INF):
		_meter.miss()
	_hide_countdown()
	_phase_label.text = ""
	var fade: Tween = create_tween()
	fade.tween_property(_music, "volume_db", -40.0, end_fade_sec)
	fade.tween_callback(_music.stop)
	await get_tree().create_timer(maxf(balance.meter_hold_sec, end_fade_sec)).timeout
	if not is_inside_tree() or _phase != Phase.HOLD:
		return
	_finish()


func _finish() -> void:
	_set_phase(Phase.DONE)
	var level: float = _meter.level
	GameState.last_shift_result = ShiftResult.new(ShiftGrading.grade_for(level, balance), level, _plan)
	SceneRouter.goto(RESULTS_SCENE)


## Fast forward (button or F): ends the shift now, from any phase before the results, with no score: grade Miss
## (the planned pastries, no bonus; upgrades still add theirs). The plan is baked and consumed as usual.
func fast_forward() -> void:
	if _phase == Phase.DONE:
		return
	StoryDirector.cancel()
	_stop_play()
	_paused = false
	if _title_tween != null:
		_title_tween.kill()
	_set_phase(Phase.DONE)
	GameState.last_shift_result = ShiftResult.new(ShiftResult.Grade.MISS, 0.0, _plan)
	SceneRouter.goto(RESULTS_SCENE)
#endregion


#region Clock and per-frame update
## Song time now: audio position compensated for mix time and output latency. Falls back to the wall clock of
## the current play segment when the audio position is not usable (no audio device, or a stale position right
## after a seek).
func _read_clock() -> float:
	var wall: float = _segment_time + (Time.get_ticks_usec() - _segment_usec) / 1000000.0
	if not _music.playing:
		return wall
	var position: float = _music.get_playback_position() + AudioServer.get_time_since_last_mix() - _output_latency
	var expected: float = SongClock.audio_position_for_beat(song, SongClock.time_to_beat(song, wall))
	var loop_len: float = SongClock.loop_length_sec(song)
	var diff: float = absf(position - expected)
	diff = minf(diff, absf(loop_len - diff))
	if diff > 0.25:
		return wall
	var raw_position: float = _music.get_playback_position()
	var t: float = _clock.sync(position)
	# Audio positions arrive in mix-sized steps; never let the clock step backwards inside a segment.
	t = maxf(t, _song_time) if _song_time - t < 0.1 else t
	# While the audio really advances, re-anchor the wall-clock fallback on it so the small drift between the
	# audio and system clocks never builds up over a long song (a stuck position still falls back after 0.25 s).
	if raw_position != _last_raw_position:
		_last_raw_position = raw_position
		_segment_time = t
		_segment_usec = Time.get_ticks_usec()
	return t


func _process(delta: float) -> void:
	if not _playing or _paused:
		return
	_song_time = _read_clock()
	var beat: float = SongClock.time_to_beat(song, _song_time)
	_lanes.set_beat(beat)
	_update_countdown(beat)
	match _phase:
		Phase.CALIBRATION:
			if beat >= SongClock.scored_start_beat(song) - 0.5:
				_begin_scored()
		Phase.SCORED:
			var missed: Array[int] = _judge.advance(_song_time)
			for i: int in missed:
				_meter.miss()
			if not missed.is_empty():
				_signal_miss()
			if beat >= SongClock.scored_end_beat(song):
				_end_song()
	_update_melody(delta, false)


func _update_countdown(beat: float) -> void:
	_music.volume_db = RhythmTiming.countdown_volume_db(beat, _resume_beat, balance.countdown_beats, countdown_duck_db)
	var n: int = RhythmTiming.countdown_number(beat, _resume_beat, balance.countdown_beats)
	if n == _last_count:
		return
	_last_count = n
	if n > 0:
		_show_count(n)
	else:
		_hide_countdown()


func _show_count(n: int) -> void:
	_countdown.text = str(n)
	_countdown.pivot_offset = _countdown.size * 0.5
	_countdown.modulate.a = 1.0
	_countdown.scale = Vector2(1.6, 1.6)
	var tween: Tween = create_tween()
	tween.tween_property(_countdown, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tick.play()


func _hide_countdown() -> void:
	_countdown.modulate.a = 0.0
#endregion


#region Music stems and main theme gating
## Builds this scene's own synchronized stream (never mutates the shared SongData): backing + main theme.
func _setup_music() -> void:
	if song.melody_audio == null:
		_music.stream = song.audio
		return
	_stems = AudioStreamSynchronized.new()
	_stems.stream_count = 2
	_stems.set_sync_stream(0, song.audio)
	_stems.set_sync_stream(1, song.melody_audio)
	_stems.set_sync_stream_volume(0, 0.0)
	_stems.set_sync_stream_volume(1, 0.0)
	_music.stream = _stems
	_melody_gain = 1.0


## True when the main theme should be heard now ([MelodyGate]).
func is_melody_audible() -> bool:
	return MelodyGate.is_audible(_judge, _song_time, SongClock.beat_to_time(song, SongClock.scored_start_beat(song)))


## Main-theme stem volume in dB as currently mixed (test and screenshot API).
func get_melody_volume_db() -> float:
	return linear_to_db(_melody_gain)


## Fades the main-theme stem toward the gate's target over melody_fade_sec; [param snap] jumps straight there
## (start of play, rewinds).
func _update_melody(delta: float, snap: bool) -> void:
	if _stems == null:
		return
	var target: float = 1.0 if (_phase != Phase.SCORED or is_melody_audible()) else db_to_linear(balance.melody_muted_db)
	if snap or balance.melody_fade_sec <= 0.0:
		_melody_gain = target
	else:
		_melody_gain = move_toward(_melody_gain, target, delta / balance.melody_fade_sec)
	_stems.set_sync_stream_volume(1, maxf(linear_to_db(_melody_gain), -80.0))


## Miss feedback and the wrong note, at most once per frame (a burst of misses and stray presses in one frame is
## one feedback and one wrong note).
func _signal_miss() -> void:
	var frame: int = Engine.get_process_frames()
	if frame == _miss_feedback_frame:
		return
	_miss_feedback_frame = frame
	_show_feedback(miss_text, miss_color, false)
	_play_miss_sound()


## The muffled wrong note, once, with a little pitch spread so repeats differ.
func _play_miss_sound() -> void:
	if song.miss_sound == null or _instant:
		return
	_miss_sound.stream = song.miss_sound
	_miss_sound.volume_db = balance.miss_sound_db
	var spread: float = balance.miss_pitch_spread
	_miss_sound.pitch_scale = 1.0 + randf_range(-spread, spread)
	_miss_sound.play()
#endregion


#region Input and pause
## Touch mode: the hint below the stage (the desktop hint is the Hint label's text in the scene).
@export var touch_hint: String = "TAP anywhere: bake    II: menu"
var _desktop_hint: String = ""


func _refresh_hint() -> void:
	_hint.text = touch_hint if InputMode.is_touch() else _desktop_hint


## How the player presses: "tap" on a touch screen, "press SPACE" on a keyboard.
func _press_words() -> String:
	return "tap" if InputMode.is_touch() else "press SPACE"


## Touch mode: a finger anywhere is the rhythm press (any finger: alternate thumbs for fast bars), except on the
## fast forward and menu buttons. Read before the controls, which would otherwise take the touch (the scene's full-screen root does).
func _input(event: InputEvent) -> void:
	var touch_event := event as InputEventScreenTouch
	if touch_event == null or not touch_event.pressed or not InputMode.is_touch():
		return
	if _fast_forward_button.get_global_rect().has_point(touch_event.position) \
			or GameMenu.is_over_corner_button(touch_event.position):
		return
	if _on_press():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"rhythm_press") and not event.is_echo():
		if _on_press():
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _playing:
		pause()


## Handles one rhythm press; returns true when the scene used it.
func _on_press() -> bool:
	if not _playing or _paused or (_phase != Phase.CALIBRATION and _phase != Phase.SCORED):
		return false
	var t: float = _read_clock()
	var resume_sec: float = SongClock.beat_to_time(song, _resume_beat)
	if not RhythmTiming.accepts_press(t, resume_sec, balance.hit_window_ms / 1000.0):
		return true
	if _phase == Phase.CALIBRATION:
		if _calibration.add_press(t):
			_lanes.hide_note(roundi(SongClock.time_to_beat(song, t)))
			_show_feedback(warmup_text, warmup_color, true)
		else:
			_wobble_cauldron()
		return true
	var index: int = _judge.press(t)
	if index >= 0:
		_meter.hit()
		_lanes.hide_note(_calibration_count + index)
		_show_feedback(hit_text, hit_color, true)
	elif t < resume_sec:
		# Early press inside the count-in's last window that found no note: still part of the count-in, no penalty.
		_wobble_cauldron()
	else:
		# A stray press (SDD 12.7): every scored press is a hit or a miss and moves the meter.
		_meter.miss()
		_wobble_cauldron()
		_signal_miss()
	return true


## Opens the game menu; the song stops with it (see [method _on_game_menu_opened]).
func pause() -> void:
	GameMenu.open()


## Stops the song and the lines together (only while the song plays).
func _on_game_menu_opened() -> void:
	if _paused or not _playing or (_phase != Phase.CALIBRATION and _phase != Phase.SCORED):
		return
	_paused = true
	_paused_beat = SongClock.time_to_beat(song, _song_time)
	_music.stop()
	_hide_countdown()


func _on_game_menu_closed(resumed: bool) -> void:
	if resumed:
		resume()


## Resumes after a pause: calibration restarts from its first bar, the scored part rewinds to the start of the
## current bar; both after a count-in on the song's beat.
func resume() -> void:
	if not _paused or _phase == Phase.DONE:
		return
	if _phase == Phase.CALIBRATION:
		_start_calibration()
		return
	# Judged notes stay judged (RhythmJudge); only pending ones come back on the replay.
	for i: int in _judge.note_count():
		if _judge.state_of(i) != RhythmJudge.NoteState.PENDING:
			_lanes.hide_note(_calibration_count + i)
	_start_from(RhythmTiming.resume_beat(song, _paused_beat, false, _resume_beat))


## Leaves without baking: nothing is consumed and the plan is dropped.
func abandon() -> void:
	if _phase == Phase.DONE:
		return
	StoryDirector.cancel()
	_stop_play()
	_paused = false
	_set_phase(Phase.DONE)
	GameState.pending_shift = null
	SceneRouter.goto(BAKERY_SCENE)
#endregion


#region Feedback
func _show_phase_text(text: String) -> void:
	_phase_label.text = text
	_phase_label.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_phase_label, "modulate:a", 1.0, 0.3)


func _show_feedback(text: String, color: Color, good: bool) -> void:
	if _feedback_tween != null:
		_feedback_tween.kill()
	_feedback.text = text
	_feedback.self_modulate = color
	_feedback.pivot_offset = _feedback.size * 0.5
	_feedback.modulate.a = 1.0
	_feedback.position.y = _feedback_base_y()
	_feedback.scale = Vector2(1.5, 1.5) if good else Vector2.ONE
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(_feedback, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	_feedback_tween.parallel().tween_property(_feedback, "position:y", _feedback_base_y() - 40.0, 0.5)
	_feedback_tween.tween_property(_feedback, "modulate:a", 0.0, 0.2)
	if good:
		_bounce_cauldron()


func _feedback_base_y() -> float:
	return _cauldron.position.y - _feedback.size.y - 10.0


func _bounce_cauldron() -> void:
	if _cauldron_tween != null:
		_cauldron_tween.kill()
	_cauldron.scale = Vector2(1.25, 1.25)
	_cauldron_tween = create_tween()
	_cauldron_tween.tween_property(_cauldron, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _wobble_cauldron() -> void:
	if _cauldron_tween != null:
		_cauldron_tween.kill()
	_cauldron_tween = create_tween()
	_cauldron_tween.tween_property(_cauldron, "rotation", deg_to_rad(6.0), 0.05)
	_cauldron_tween.tween_property(_cauldron, "rotation", deg_to_rad(-6.0), 0.08)
	_cauldron_tween.tween_property(_cauldron, "rotation", 0.0, 0.05)
#endregion
