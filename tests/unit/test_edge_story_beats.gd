extends GutTest
## The first trip into the Abyss has two story beats (SDD narrative beats 1 and 2): Obi and the witch meet the parasite
## when the edge fight starts, and Obi's friend is freed when it is won. Each plays once per save, only in a real run
## and only at the edge; the flag is saved with the game. Selection runs on the shipped beats and a real GameState.

const EDGE := &"abyss_edge"

var _beats: Array[StoryBeat]


func before_each() -> void:
	_beats = StoryBeatLibrary.load_beats()
	GameState.start_new_game()


func after_each() -> void:
	GameState.start_new_game()


func _context(encounter: StringName, mode: StringName = StoryTriggers.MODE_RUN) -> Dictionary:
	return {StoryTriggers.RUN_MODE: mode, StoryTriggers.NODE_ID: &"n0_edge", StoryTriggers.TOUCH: false,
			StoryTriggers.ENCOUNTER: encounter}


func _select(trigger: StringName, context: Dictionary) -> Array[StoryBeat]:
	return BeatSelector.select(trigger, context, _beats, GameStateStoryFacts.new())


## Plays the moment as the director does for the once record: selects, then records each beat that starts.
func _play(trigger: StringName, context: Dictionary) -> Array[StoryBeat]:
	var facts := GameStateStoryFacts.new()
	var played: Array[StoryBeat] = BeatSelector.select(trigger, context, _beats, facts)
	for beat: StoryBeat in played:
		BeatSelector.record_once(beat, context, facts)
	return played


func test_the_edge_fight_start_plays_the_parasite_lines_once_per_save() -> void:
	var first: Array[StoryBeat] = _play(StoryTriggers.FIGHT_STARTING, _context(EDGE))
	assert_eq(first.size(), 1, "one beat opens the first edge fight")
	assert_eq(first[0].once, StoryBeat.OnceScope.SAVE, "once per save")
	assert_true(GameState.get_flag(first[0].get_once_flag()), "its save flag is set when it starts")
	assert_true(_play(StoryTriggers.FIGHT_STARTING, _context(EDGE)).is_empty(), "never again")


func test_the_freed_friend_plays_once_per_save_when_the_edge_fight_is_won() -> void:
	var first: Array[StoryBeat] = _play(StoryTriggers.FIGHT_WON, _context(EDGE))
	assert_eq(first.size(), 1, "one beat follows the first edge victory")
	assert_eq(first[0].once, StoryBeat.OnceScope.SAVE)
	assert_eq(first[0].stage_prop, StoryBeat.PROP_OBI_FRIEND, "the friend is in the room for it")
	assert_true(GameState.get_flag(first[0].get_once_flag()))
	assert_true(_play(StoryTriggers.FIGHT_WON, _context(EDGE)).is_empty(), "never again")


func test_neither_beat_plays_elsewhere() -> void:
	var ours: Array[StringName] = [&"obi_strange_creature", &"obi_friend_freed"]
	for trigger: StringName in [StoryTriggers.FIGHT_STARTING, StoryTriggers.FIGHT_WON]:
		for context: Dictionary in [_context(&"mite_pair"), _context(EDGE, StoryTriggers.MODE_PROLOGUE)]:
			for beat: StoryBeat in _select(trigger, context):
				assert_false(ours.has(beat.id), "%s: %s does not play for %s" % [trigger, beat.id, context])
	for beat: StoryBeat in _select(StoryTriggers.FIGHT_LOST, _context(EDGE)):
		assert_eq(beat.stage_prop, &"", "%s: a lost fight frees nobody" % beat.id)


func test_the_two_beats_have_their_own_flags_and_timelines() -> void:
	var opening: StoryBeat = _select(StoryTriggers.FIGHT_STARTING, _context(EDGE))[0]
	var freeing: StoryBeat = _select(StoryTriggers.FIGHT_WON, _context(EDGE))[0]
	assert_ne(opening.get_once_flag(), freeing.get_once_flag())
	for beat: StoryBeat in [opening, freeing]:
		for timeline: StringName in beat.timelines():
			assert_true(String(timeline).begins_with("beat_"), "%s: timelines are named beat_<area>_<name>" % beat.id)


func test_the_flags_survive_a_save_and_load() -> void:
	_play(StoryTriggers.FIGHT_STARTING, _context(EDGE))
	_play(StoryTriggers.FIGHT_WON, _context(EDGE))
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameStateCodec.encode(GameState)))
	GameState.start_new_game()
	assert_eq(_select(StoryTriggers.FIGHT_WON, _context(EDGE)).size(), 1, "a new game plays them again")
	var problem: String = GameStateCodec.decode(data, GameState)
	assert_eq(problem, "", "the save loads")
	assert_true(_select(StoryTriggers.FIGHT_STARTING, _context(EDGE)).is_empty(), "the opening stays spent after loading")
	assert_true(_select(StoryTriggers.FIGHT_WON, _context(EDGE)).is_empty(), "the freeing stays spent after loading")
