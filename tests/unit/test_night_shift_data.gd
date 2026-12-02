extends GutTest
## Night shift data invariants (Night Shift SDD 11.8c): checks that survive any tuning.

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")
const NIGHT: NightConfig = preload("res://data/night_shift/night_config.tres")
const BALANCE: RhythmBalance = preload("res://data/night_shift/rhythm_balance.tres")


func test_every_recipe_fits_the_night() -> void:
	assert_false(BOOK.recipes.is_empty())
	for recipe: RecipeData in BOOK.recipes:
		assert_between(recipe.slot_cost, 2, NIGHT.total_slots, "%s slot cost within [2, total slots]" % recipe.id)
		assert_gte(recipe.base_yield, 1, "%s yields something" % recipe.id)


func test_rhythm_balance_is_consistent() -> void:
	assert_lt(BALANCE.good_threshold, BALANCE.perfect_threshold, "Good starts below Perfect")
	assert_lte(BALANCE.perfect_threshold, 1.0)
	assert_gt(BALANCE.meter_fill_per_hit, 0.0, "hits fill the meter")
	assert_gt(BALANCE.hit_window_ms, 0.0)


func test_song_and_chart_fit_the_scored_part() -> void:
	var song: SongData = load("res://data/night_shift/song.tres") as SongData
	assert_not_null(song, "song.tres loads as SongData")
	if song == null:
		return
	assert_not_null(song.audio, "song has audio")
	assert_not_null(song.chart, "song has a chart")
	if song.audio == null or song.chart == null:
		return
	var beats: PackedFloat32Array = song.chart.note_beats
	assert_false(beats.is_empty(), "chart has notes")
	assert_gt(song.scored_bars, 0, "song has a scored part")
	var scored_beats: float = float(song.scored_bars * song.beats_per_bar)
	for i: int in beats.size():
		assert_between(beats[i], 0.0, scored_beats - 0.001, "note %d inside the scored part" % i)
		if i > 0:
			assert_gt(beats[i], beats[i - 1], "chart sorted at %d" % i)
	var loop_sec: float = float(song.loop_bars * song.beats_per_bar) * song.seconds_per_beat()
	assert_almost_eq(song.audio.get_length(), loop_sec, 0.010, "audio is exactly one loop")
	var wav: AudioStreamWAV = song.audio as AudioStreamWAV
	if wav != null:
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "song wav loops forward")


func test_perfect_is_reachable_by_hitting_every_note() -> void:
	var song: SongData = load("res://data/night_shift/song.tres") as SongData
	var notes: int = SongClock.scored_note_beats(song).size()
	var full: float = RhythmTiming.meter_after(RhythmTiming.hit_pattern(notes, 1.0), BALANCE)
	assert_eq(ShiftGrading.grade_for(full, BALANCE), ShiftResult.Grade.PERFECT,
		"%d notes x %.3f fill reach the Perfect threshold" % [notes, BALANCE.meter_fill_per_hit])


func test_melody_stem_matches_the_backing() -> void:
	var song: SongData = load("res://data/night_shift/song.tres") as SongData
	assert_not_null(song.melody_audio, "song has a main-theme stem")
	assert_not_null(song.miss_sound, "song has a wrong-note sound")
	if song.audio == null or song.melody_audio == null:
		return
	assert_almost_eq(song.melody_audio.get_length(), song.audio.get_length(), 0.001, "stems are the same length")
	var wav: AudioStreamWAV = song.melody_audio as AudioStreamWAV
	if wav != null:
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "melody stem loops forward")


func test_jingles_are_set() -> void:
	assert_not_null(BALANCE.jingle_good, "Good jingle set")
	assert_not_null(BALANCE.jingle_perfect, "Perfect jingle set")
