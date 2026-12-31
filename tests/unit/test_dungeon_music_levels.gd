extends GutTest
## How loud the dungeon's loops and the boss track are (DungeonMusicLevels): the corridor's fade follows the witch's place,
## the boss has his own track, and after him there is silence.

const LONG: float = 100.0

var _settings: DungeonMusicSettings
var _levels: DungeonMusicLevels


func before_each() -> void:
	_settings = DungeonMusicSettings.new()
	_settings.silent_at = 0.5
	_settings.follow_seconds = 1.0
	_settings.fade_in_seconds = 2.0
	_settings.fade_out_seconds = 1.0
	_settings.boss_fade_in_seconds = 0.0
	_settings.boss_fade_out_seconds = 4.0
	_levels = DungeonMusicLevels.new(_settings)


func _assert_gains(exploration: float, combat: float, boss: float, text: String) -> void:
	assert_almost_eq(_levels.exploration_gain(), exploration, 0.001, "exploration: " + text)
	assert_almost_eq(_levels.combat_gain(), combat, 0.001, "combat: " + text)
	assert_almost_eq(_levels.boss_gain(), boss, 0.001, "boss: " + text)


func test_the_corridor_fades_the_music_out_by_the_given_share() -> void:
	assert_eq(DungeonMusicLevels.approach_gain(0.0, 0.5), 1.0)
	assert_almost_eq(DungeonMusicLevels.approach_gain(0.25, 0.5), 0.5, 0.001)
	assert_eq(DungeonMusicLevels.approach_gain(0.5, 0.5), 0.0)
	assert_eq(DungeonMusicLevels.approach_gain(1.0, 0.5), 0.0)
	assert_almost_eq(DungeonMusicLevels.approach_gain(0.5, 1.0), 0.5, 0.001)


func test_it_follows_her_down_the_corridor_and_back() -> void:
	for place: Array in [[0.0, 1.0], [0.25, 0.5], [0.5, 0.0], [1.0, 0.0], [0.25, 0.5], [0.0, 1.0]]:
		_levels.way = place[0]
		_levels.step(LONG)
		_assert_gains(place[1], 0.0, 0.0, "at %s" % place[0])
		assert_true(_levels.are_loops_on(), "the loops keep running in step")


func test_being_placed_far_away_is_a_quick_fade_not_a_jump() -> void:
	_levels.step(LONG)
	_levels.way = 1.0
	_levels.step(0.1)
	_assert_gains(0.9, 0.0, 0.0, "a tenth of the follow time")


func test_a_run_that_begins_in_the_arena_begins_silent() -> void:
	_levels.way = 1.0
	_levels.step(0.0)
	for i: int in 30:
		_levels.step(0.1)
		_assert_gains(0.0, 0.0, 0.0, "nothing is heard first")


func test_a_common_fight_is_heard_in_the_corridor_too() -> void:
	_levels.way = 0.8
	_levels.step(LONG)
	_levels.fight = DungeonMusicLevels.Fight.COMMON
	_levels.step(LONG)
	_assert_gains(0.0, 1.0, 0.0, "in the fight")
	_levels.fight = DungeonMusicLevels.Fight.NONE
	_levels.way = 0.0
	_levels.step(LONG)
	_assert_gains(1.0, 0.0, 0.0, "after it")


func test_the_boss_track_plays_alone_and_leaves_silence() -> void:
	_levels.way = 1.0
	_levels.step(LONG)
	_levels.fight = DungeonMusicLevels.Fight.BOSS
	_levels.step(0.01)
	_assert_gains(0.0, 0.0, 1.0, "at full at once")
	_levels.fight = DungeonMusicLevels.Fight.NONE
	_levels.boss_beaten = true
	_levels.step(1.0)
	_assert_gains(0.0, 0.0, 0.75, "fading over its own seconds")
	_levels.step(LONG)
	_levels.way = 0.0
	_levels.step(LONG)
	_assert_gains(0.0, 0.0, 0.0, "back at the corridor's start")
	_levels.fight = DungeonMusicLevels.Fight.COMMON
	_levels.step(LONG)
	_assert_gains(0.0, 0.0, 0.0, "whatever she still meets")
	assert_false(_levels.are_loops_on())


func test_a_lost_fight_fades_out_for_good() -> void:
	for fight: DungeonMusicLevels.Fight in [DungeonMusicLevels.Fight.COMMON, DungeonMusicLevels.Fight.BOSS]:
		_levels = DungeonMusicLevels.new(_settings)
		_levels.step(LONG)
		_levels.fight = fight
		_levels.step(LONG)
		_levels.lost = true
		_levels.step(0.5)
		assert_almost_eq(maxf(_levels.combat_gain(), _levels.boss_gain()), 0.5, 0.001, "half the fade")
		_levels.step(LONG)
		_assert_gains(0.0, 0.0, 0.0, "gone")
		assert_false(_levels.are_loops_on())


func test_a_run_resumed_in_a_fight_skips_its_fade() -> void:
	_settings.boss_fade_in_seconds = 5.0
	_levels.fight = DungeonMusicLevels.Fight.BOSS
	_levels.skip_fight_fade()
	_assert_gains(0.0, 0.0, 1.0, "the boss")
