extends GutTest
## Rhythm judging, calibration and song beat maths (Night Shift SDD 12.3, 12.5, 13.5).
## Fixture song: 120 BPM (0.5 s per beat), 8 calibration beats, 1-bar audio loops, the chart played once.

const K := preload("res://tests/support/night_shift_kit.gd")


func test_scored_notes_follow_the_song_timeline() -> void:
	var song: SongData = K.song([0.0, 2.0, 2.5, 4.0, 6.0, 6.5] as Array[float], 2)
	var judge := RhythmJudge.new(song, K.balance(), 0.0)
	assert_eq(judge.note_beats(), PackedFloat32Array([8.0, 10.0, 10.5, 12.0, 14.0, 14.5]))
	assert_eq(judge.note_times(), PackedFloat32Array([4.0, 5.0, 5.25, 6.0, 7.0, 7.25]))
	assert_eq(SongClock.scored_end_beat(song), 16.0)


func test_press_hits_inside_the_window_only() -> void:
	var song: SongData = K.song([0.0, 2.0] as Array[float], 1)  # notes at 4.0 s and 5.0 s, window 0.1 s
	var judge := RhythmJudge.new(song, K.balance(), 0.0)
	assert_eq(judge.press(3.5), RhythmJudge.STRAY, "a press matching no note is a stray press")
	assert_eq(judge.press(4.09), 0)
	assert_eq(judge.press(4.0), RhythmJudge.STRAY, "a note is judged once")
	assert_eq(judge.press(4.85), RhythmJudge.STRAY, "outside the window")
	assert_eq(judge.press(4.95), 1)
	assert_true(judge.is_done())
	assert_eq(judge.hits(), 2)
	assert_eq(judge.misses(), 0, "stray presses never turn a note into a miss (the melody gate stays per note)")
	assert_eq(judge.strays(), 3)


## Plays a whole song with presses at [param press_times], driving a meter as the scene does: hit fills, a missed
## note or a stray press drops it.
func _play(song: SongData, balance: RhythmBalance, press_times: Array[float]) -> Dictionary:
	var judge := RhythmJudge.new(song, balance, 0.0)
	var meter := BakingMeter.new(balance)
	for t: float in press_times:
		for i: int in judge.advance(t):
			meter.miss()
		if judge.press(t) >= 0:
			meter.hit()
		else:
			meter.miss()
	for i: int in judge.advance(INF):
		meter.miss()
	return {"judge": judge, "level": meter.level}


func test_mashing_is_not_perfect() -> void:
	var every_beat: Array[float] = []
	for b: int in 32:
		every_beat.append(float(b))
	var song: SongData = K.song(every_beat, 8)  # a note every beat, 32 notes
	var balance: RhythmBalance = K.balance(0.04, 0.02)
	var on_beat: Array[float] = []
	for t: float in RhythmJudge.new(song, balance, 0.0).note_times():
		on_beat.append(t)
	var clean: Dictionary = _play(song, balance, on_beat)
	assert_eq(ShiftGrading.grade_for(clean.level, balance), ShiftResult.Grade.PERFECT, "control: clean play is Perfect")
	var mash: Array[float] = []
	var t: float = SongClock.beat_to_time(song, SongClock.scored_start_beat(song))
	while t < SongClock.beat_to_time(song, SongClock.scored_end_beat(song)):
		mash.append(t)
		t += 0.125
	var mashed: Dictionary = _play(song, balance, mash)
	var judge: RhythmJudge = mashed.judge
	assert_eq(judge.hits(), judge.note_count(), "mashing every 125 ms catches every note...")
	assert_gt(judge.strays(), 0, "...but most presses are strays")
	assert_ne(ShiftGrading.grade_for(mashed.level, balance), ShiftResult.Grade.PERFECT,
		"stray penalties keep mashing below Perfect")


func test_advance_marks_misses_after_the_window() -> void:
	var song: SongData = K.song([0.0, 2.0] as Array[float], 1)
	var judge := RhythmJudge.new(song, K.balance(), 0.0)
	assert_true(judge.advance(4.05).is_empty(), "window still open")
	assert_eq(judge.advance(4.2), [0] as Array[int])
	assert_true(judge.advance(4.3).is_empty(), "reported once")
	assert_eq(judge.press(4.05), RhythmJudge.STRAY, "a missed note cannot be hit late")
	assert_eq(judge.press(5.0), 1)
	assert_true(judge.advance(9.0).is_empty())
	assert_true(judge.is_done())
	assert_eq(judge.state_of(0), RhythmJudge.NoteState.MISS)
	assert_eq(judge.state_of(1), RhythmJudge.NoteState.HIT)


func test_offset_is_applied_to_presses_and_misses() -> void:
	var song: SongData = K.song([0.0] as Array[float], 1)  # note at 4.0 s
	var late := RhythmJudge.new(song, K.balance(), 0.2)
	assert_true(late.advance(4.25).is_empty(), "4.25 - 0.2 = 4.05: window still open")
	assert_eq(late.press(4.22), 0, "4.22 - 0.2 = 4.02 is a hit")
	var plain := RhythmJudge.new(song, K.balance(), 0.0)
	assert_eq(plain.press(4.22), -1, "without the offset the same press misses the window")


func test_calibration_mean_offset() -> void:
	var song: SongData = K.song([0.0] as Array[float])
	var cal := Calibration.new(song, 4)
	for beat: int in 4:
		assert_true(cal.add_press(beat * 0.5 + 0.08 + beat * 0.01))  # 0.08, 0.09, 0.10, 0.11
	assert_eq(cal.count(), 4)
	assert_almost_eq(cal.offset(0.0), 0.095, 0.0001)


func test_calibration_ignores_doubles_and_presses_outside() -> void:
	var song: SongData = K.song([0.0] as Array[float])
	var cal := Calibration.new(song, 4)
	assert_true(cal.add_press(0.02))
	assert_false(cal.add_press(0.05), "second press on the same beat")
	assert_false(cal.add_press(-0.4), "before the first beat")
	assert_false(cal.add_press(4.0), "beat 8 is the first scored beat, not calibration")
	assert_true(cal.add_press(3.4), "beat 7 (3.5 s), slightly early")
	assert_eq(cal.count(), 2)


func test_calibration_falls_back_with_too_few_presses() -> void:
	var song: SongData = K.song([0.0] as Array[float])
	var cal := Calibration.new(song, 4)
	cal.add_press(0.1)
	cal.add_press(0.6)
	cal.add_press(1.1)
	assert_eq(cal.offset(0.05), 0.05, "3 presses < 4: fallback")
	assert_eq(cal.offset(), 0.0, "default fallback is zero")
	cal.add_press(1.6)
	assert_almost_eq(cal.offset(0.05), 0.1, 0.0001)


func test_calibration_discards_outliers() -> void:
	var song: SongData = K.song([0.0] as Array[float])
	var cal := Calibration.new(song, 4, 150.0)
	assert_false(cal.add_press(0.2), "200 ms late on beat 0: outlier")
	assert_false(cal.add_press(1.3), "beat 2 (1.0 s) 300 ms late: outlier")
	assert_true(cal.add_press(0.6), "beat 1, 100 ms late")
	assert_true(cal.add_press(1.86), "beat 4 (2.0 s), 140 ms early: inside the limit")
	assert_eq(cal.count(), 2)


func test_calibration_offset_is_clamped() -> void:
	var song: SongData = K.song([0.0] as Array[float])
	var cal := Calibration.new(song, 4, 80.0)
	assert_eq(cal.offset(0.5), 0.08, "a stale out-of-range fallback is clamped too")
	assert_eq(cal.offset(-0.5), -0.08)
	for beat: int in 4:
		assert_true(cal.add_press(beat * 0.5 + 0.079))
	assert_almost_eq(cal.offset(0.0), 0.079, 0.0001, "presses just inside the limit")
	assert_true(absf(cal.offset(0.0)) <= 0.08)


func test_song_clock_maps_beats_to_audio_and_counts_loops() -> void:
	var song: SongData = K.song([0.0] as Array[float], 2, 2)  # loop = 8 beats = 4 s
	song.first_beat_offset_sec = 0.1
	assert_almost_eq(SongClock.audio_position_for_beat(song, 0.0), 0.1, 0.0001)
	assert_almost_eq(SongClock.audio_position_for_beat(song, 9.0), 0.6, 0.0001, "beat 9 is beat 1 of the second loop")
	assert_eq(SongClock.bar_start_beat(song, 10.5), 8.0)
	var clock := SongClock.new(song)
	assert_almost_eq(clock.seek_beat(0.0), 0.1, 0.0001)
	assert_almost_eq(clock.sync(3.9), 3.8, 0.0001)
	assert_almost_eq(clock.sync(0.2), 4.1, 0.0001, "wrapped: one loop counted")
	assert_eq(clock.loops(), 1)
	assert_almost_eq(clock.seek_beat(17.0), 0.6, 0.0001, "rewind/seek into the third loop")
	assert_eq(clock.loops(), 2)
	assert_almost_eq(clock.sync_beat(0.6), 17.0, 0.0001)
