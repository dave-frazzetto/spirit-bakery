extends GutTest
## Pastry Time timing maths (RhythmTiming): converging-line progress, pause rewind, beat-timed countdown and the
## instant play-through used by the test API. In-memory fixtures only.

const K = preload("res://tests/support/night_shift_kit.gd")


func _song() -> SongData:
	var beats: Array[float] = [0.0, 2.0]
	return K.song(beats, 3, 2)


func test_lines_enter_at_the_edges_lead_beats_early_and_meet_on_the_note() -> void:
	assert_almost_eq(RhythmTiming.lane_progress(10.0, 8.0, 2.0), 0.0, 0.0001, "enter lead beats early")
	assert_almost_eq(RhythmTiming.lane_progress(10.0, 9.0, 2.0), 0.5, 0.0001, "constant speed")
	assert_almost_eq(RhythmTiming.lane_progress(10.0, 10.0, 2.0), 1.0, 0.0001, "meet on the beat")
	assert_lt(RhythmTiming.lane_progress(10.0, 7.0, 2.0), 0.0, "not on screen yet")
	assert_gt(RhythmTiming.lane_progress(10.0, 10.5, 2.0), 1.0, "past the croissant")


func test_scored_pause_rewinds_to_the_start_of_the_bar() -> void:
	var song: SongData = _song()
	# Calibration is beats 0-7, the scored part starts at 8.
	assert_eq(RhythmTiming.resume_beat(song, 13.7, false), 12.0)
	assert_eq(RhythmTiming.resume_beat(song, 12.0, false), 12.0, "on a downbeat stays there")
	assert_eq(RhythmTiming.resume_beat(song, 8.4, false), 8.0)


func test_scored_pause_never_rewinds_into_calibration() -> void:
	assert_eq(RhythmTiming.resume_beat(_song(), 7.8, false), 8.0)


func test_pause_during_count_in_resumes_at_the_same_beat() -> void:
	var song: SongData = _song()
	# Count-in toward beat 12 (music from beat 8): pausing at 10.5 must not rewind another bar.
	assert_eq(RhythmTiming.resume_beat(song, 10.5, false, 12.0), 12.0)
	assert_eq(RhythmTiming.resume_beat(song, 11.99, false, 12.0), 12.0)
	# Repeated pauses in the count-in stay on the same beat.
	var at: float = 12.0
	for i: int in 3:
		at = RhythmTiming.resume_beat(song, RhythmTiming.countdown_start_beat(at, 4) + 1.0, false, at)
	assert_eq(at, 12.0)
	# After the resume beat it rewinds to the bar start as usual.
	assert_eq(RhythmTiming.resume_beat(song, 13.7, false, 12.0), 12.0)
	assert_eq(RhythmTiming.resume_beat(song, 17.2, false, 12.0), 16.0)


func test_calibration_pause_restarts_calibration() -> void:
	assert_eq(RhythmTiming.resume_beat(_song(), 5.5, true), 0.0)


func test_countdown_counts_down_one_number_per_song_beat() -> void:
	# Resume on beat 12 with a 4-beat countdown: the music starts on beat 8.
	assert_eq(RhythmTiming.countdown_start_beat(12.0, 4), 8.0)
	assert_eq(RhythmTiming.countdown_number(7.99, 12.0, 4), 0, "before the countdown")
	assert_eq(RhythmTiming.countdown_number(8.0, 12.0, 4), 4)
	assert_eq(RhythmTiming.countdown_number(9.5, 12.0, 4), 3)
	assert_eq(RhythmTiming.countdown_number(10.0, 12.0, 4), 2)
	assert_eq(RhythmTiming.countdown_number(11.99, 12.0, 4), 1)
	assert_eq(RhythmTiming.countdown_number(12.0, 12.0, 4), 0, "play resumes")


func test_presses_during_the_countdown_are_ignored_except_within_a_window_of_the_resume() -> void:
	assert_false(RhythmTiming.accepts_press(4.5, 6.0, 0.1))
	assert_true(RhythmTiming.accepts_press(5.95, 6.0, 0.1), "an early hit on the first note still lands")
	assert_true(RhythmTiming.accepts_press(6.2, 6.0, 0.1))


func test_music_fades_up_over_the_countdown() -> void:
	assert_almost_eq(RhythmTiming.countdown_volume_db(8.0, 12.0, 4, -12.0), -12.0, 0.001)
	assert_almost_eq(RhythmTiming.countdown_volume_db(10.0, 12.0, 4, -12.0), -6.0, 0.001)
	assert_eq(RhythmTiming.countdown_volume_db(12.0, 12.0, 4, -12.0), 0.0)


func test_hit_pattern_hits_the_requested_share_spread_over_the_song() -> void:
	var pattern: Array[bool] = RhythmTiming.hit_pattern(10, 0.5)
	assert_eq(pattern.size(), 10)
	assert_eq(pattern.count(true), 5)
	assert_ne(pattern.slice(0, 5).count(true), 5, "not all hits first")
	assert_eq(RhythmTiming.hit_pattern(7, 1.0).count(true), 7)
	assert_eq(RhythmTiming.hit_pattern(7, 0.0).count(true), 0)
	assert_eq(RhythmTiming.hit_pattern(7, 2.0).count(true), 7, "clamped")


func test_instant_meter_follows_the_pattern() -> void:
	var balance: RhythmBalance = K.balance(0.1, 0.05)
	assert_almost_eq(RhythmTiming.meter_after(RhythmTiming.hit_pattern(12, 1.0), balance), 1.0, 0.0001)
	assert_almost_eq(RhythmTiming.meter_after(RhythmTiming.hit_pattern(12, 0.0), balance), 0.0, 0.0001)
	var miss_hit: Array[bool] = [false, true, true, false]
	assert_almost_eq(RhythmTiming.meter_after(miss_hit, balance), 0.15, 0.0001, "clamped at 0 then +0.2 -0.05")
