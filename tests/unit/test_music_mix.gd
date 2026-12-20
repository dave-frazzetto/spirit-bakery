extends GutTest
## The dungeon music's crossfade maths (MusicMix).


func test_the_ends_of_the_mix_play_one_loop_alone() -> void:
	assert_almost_eq(MusicMix.gains(0.0).x, 1.0, 0.0001)
	assert_almost_eq(MusicMix.gains(0.0).y, 0.0, 0.0001)
	assert_almost_eq(MusicMix.gains(1.0).x, 0.0, 0.0001)
	assert_almost_eq(MusicMix.gains(1.0).y, 1.0, 0.0001)


func test_the_power_stays_even_through_the_crossfade() -> void:
	for step: int in 11:
		var gains: Vector2 = MusicMix.gains(step / 10.0)
		assert_almost_eq(gains.x * gains.x + gains.y * gains.y, 1.0, 0.0001)


func test_a_fade_moves_by_its_share_of_the_time_and_stops_at_the_target() -> void:
	assert_almost_eq(MusicMix.toward(0.0, 1.0, 0.5, 2.0), 0.25, 0.0001)
	assert_almost_eq(MusicMix.toward(0.9, 1.0, 0.5, 2.0), 1.0, 0.0001)
	assert_almost_eq(MusicMix.toward(1.0, 0.0, 0.5, 2.0), 0.75, 0.0001)


func test_a_fade_of_no_seconds_is_instant() -> void:
	assert_eq(MusicMix.toward(0.2, 1.0, 0.016, 0.0), 1.0)


func test_silence_has_a_floor_in_db() -> void:
	assert_eq(MusicMix.to_db(0.0), MusicMix.SILENT_DB)
	assert_almost_eq(MusicMix.to_db(1.0), 0.0, 0.0001)
