extends GutTest
## Main theme gating rule (MelodyGate, slice contract "Designer additions").
## Fixture song: 120 BPM, 8 calibration beats (scored part from 4.0 s), notes at 4.0 s, 5.0 s and 6.0 s, window 0.1 s.

const K := preload("res://tests/support/night_shift_kit.gd")
const SCORED_START := 4.0

var _judge: RhythmJudge


func before_each() -> void:
	_judge = RhythmJudge.new(K.song([0.0, 2.0, 4.0] as Array[float], 1, 2), K.balance(), 0.0)


func test_segments_start_one_window_before_each_note() -> void:
	assert_eq(MelodyGate.owner_index(_judge, 3.85), -1, "before the first segment")
	assert_eq(MelodyGate.owner_index(_judge, 3.9), 0, "t_0 - window starts note 0's segment")
	assert_eq(MelodyGate.owner_index(_judge, 4.89), 0)
	assert_eq(MelodyGate.owner_index(_judge, 4.9), 1, "t_1 - window starts note 1's segment")
	assert_eq(MelodyGate.owner_index(_judge, 5.95), 2)
	assert_eq(MelodyGate.owner_index(_judge, 99.0), 2, "the last note owns the rest of the song")


func test_pending_notes_keep_the_theme() -> void:
	for t: float in [4.0, 4.5, 5.0, 6.5]:
		assert_true(MelodyGate.is_audible(_judge, t, SCORED_START), "pending at %s" % t)


func test_hit_keeps_the_theme() -> void:
	assert_eq(_judge.press(4.02), 0)
	assert_true(_judge.advance(4.5).is_empty())
	assert_true(MelodyGate.is_audible(_judge, 4.5, SCORED_START))


func test_miss_mutes_until_the_next_notes_segment() -> void:
	assert_eq(_judge.advance(4.2), [0] as Array[int])
	assert_false(MelodyGate.is_audible(_judge, 4.2, SCORED_START))
	assert_false(MelodyGate.is_audible(_judge, 4.89, SCORED_START), "still note 0's segment")
	assert_true(MelodyGate.is_audible(_judge, 4.9, SCORED_START), "note 1's segment: pending again")
	assert_eq(_judge.press(5.0), 1)
	assert_true(MelodyGate.is_audible(_judge, 5.5, SCORED_START), "a hit brings the theme back")


func test_a_miss_after_a_hit_mutes_only_its_own_segment() -> void:
	assert_eq(_judge.press(4.0), 0)
	assert_eq(_judge.advance(5.2), [1] as Array[int])
	assert_true(MelodyGate.is_audible(_judge, 4.5, SCORED_START), "rewound replay of the hit note stays audible")
	assert_false(MelodyGate.is_audible(_judge, 5.5, SCORED_START))
	assert_true(MelodyGate.is_audible(_judge, 5.95, SCORED_START))


func test_calibration_is_always_audible() -> void:
	# All notes missed: the calibration part (before the scored start) still plays the theme, even inside
	# the first note's early window.
	assert_eq(_judge.advance(INF).size(), 3)
	assert_true(MelodyGate.is_audible(_judge, 0.0, SCORED_START))
	assert_true(MelodyGate.is_audible(_judge, 3.95, SCORED_START), "inside t_0 - window but still calibration")
	assert_false(MelodyGate.is_audible(_judge, 4.0, SCORED_START))


func test_a_song_without_notes_is_always_audible() -> void:
	var empty := RhythmJudge.new(K.song([] as Array[float], 1), K.balance(), 0.0)
	assert_true(MelodyGate.is_audible(empty, 10.0, SCORED_START))
