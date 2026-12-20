extends GutTest
## Where the home music plays (HomeMusicSettings) and how the HomeMusic autoload's script follows the scenes.

const HOME_MUSIC := preload("res://core/autoload/home_music.gd")

var _settings: HomeMusicSettings
var _music: HOME_MUSIC


func before_each() -> void:
	_settings = HomeMusicSettings.new()
	_settings.music = AudioStreamGenerator.new()
	_settings.silent_scenes = [&"cellar"]
	_settings.return_delay_by_scene = {&"party": 5.0}
	_settings.fade_in_seconds = 2.0
	_settings.fade_out_seconds = 1.0
	_music = HOME_MUSIC.new()
	_music.settings = _settings
	add_child_autofree(_music)
	# The test steps the fades by hand.
	_music.set_process(false)


func _step(seconds: float) -> void:
	_music._process(seconds)


func test_it_plays_everywhere_but_in_the_silent_scenes() -> void:
	assert_true(_settings.plays_in(&"kitchen"))
	assert_false(_settings.plays_in(&"cellar"))
	assert_false(_settings.plays_in(&""), "no known scene")


func test_it_fades_in_and_goes_on_from_scene_to_scene() -> void:
	_music.follow_scene(&"kitchen")
	_step(1.0)
	assert_almost_eq(_music.get_level(), 0.5, 0.001)
	_step(1.0)
	_music.follow_scene(&"garden")
	_step(0.1)
	assert_almost_eq(_music.get_level(), 1.0, 0.001)
	assert_true(_music.playing)


func test_a_silent_scene_fades_it_out_and_pauses_it() -> void:
	_music.follow_scene(&"kitchen")
	_step(2.0)
	_music.follow_scene(&"cellar")
	_step(1.0)
	assert_eq(_music.get_level(), 0.0)
	assert_true(_music.stream_paused)
	_music.follow_scene(&"kitchen")
	_step(0.5)
	assert_false(_music.stream_paused, "it comes back")


func test_it_waits_for_the_scene_s_delay_only_when_it_was_silent() -> void:
	_music.follow_scene(&"party")
	_step(4.0)
	assert_false(_music.playing)
	_step(1.0)
	_step(1.0)
	assert_true(_music.playing)
	_step(2.0)
	_music.follow_scene(&"party")
	_step(0.1)
	assert_almost_eq(_music.get_level(), 1.0, 0.001, "already playing: no gap")


func test_the_game_s_settings_have_a_loop_and_name_real_scenes() -> void:
	var settings: HomeMusicSettings = load("res://data/audio/home_music_settings.tres")
	assert_not_null(settings.music)
	assert_true((settings.music as AudioStreamOggVorbis).loop, "Loop is on in the Import tab")
	for id: StringName in settings.silent_scenes + settings.return_delay_by_scene.keys():
		assert_true(SceneRouter.has_scene(id), "unknown scene '%s'" % id)
	assert_false(settings.plays_in(&"prologue"))
	assert_false(settings.plays_in(&"dungeon"))
