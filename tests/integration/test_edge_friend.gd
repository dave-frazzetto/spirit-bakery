extends PlaythroughTest
## The first edge fight (SDD narrative beats 1 and 2): its two once-per-save beats play around the fight, the freed
## friend stands in the room while the lines play and is gone after them, and play goes on (bones, offer, door) with
## the dialogue skipped, also when the game is saved and resumed around it.

var _started: Array[StringName] = []
var _finished: Array[StringName] = []


func before_each() -> void:
	await super.before_each()
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	_started.clear()
	_finished.clear()
	EventBus.story_beat_started.connect(_on_started)
	EventBus.story_beat_finished.connect(_on_finished)


func after_each() -> void:
	EventBus.story_beat_started.disconnect(_on_started)
	EventBus.story_beat_finished.disconnect(_on_finished)
	await super.after_each()


func _on_started(id: StringName) -> void:
	_started.append(id)


func _on_finished(id: StringName) -> void:
	_finished.append(id)


func _friends(dungeon: DungeonRun) -> int:
	var count: int = 0
	for child: Node in dungeon.get_world().get_children():
		if child is FreedFriend and not (child as FreedFriend).is_gone():
			count += 1
	return count


func _edge_dungeon() -> DungeonRun:
	var dungeon: DungeonRun = await open_dungeon()
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	assert_eq(dungeon.get_run().current_node_id, &"n0_edge", "the run starts at the edge")
	return dungeon


func test_winning_the_first_edge_fight_plays_both_beats_then_play_goes_on() -> void:
	var dungeon: DungeonRun = await _edge_dungeon()
	var guard: WorldEnemy = guard_for(dungeon.get_world(), 0)
	var scene: CombatScene = await start_fight(dungeon, guard)
	assert_eq(_started.size(), 1, "the parasite lines played as the fight started")
	assert_eq(_finished, _started, "and ended before the fight")
	var opening: Array[StringName] = _started.duplicate()
	scene.finish(true)
	await settle_reward(dungeon, true)
	assert_eq(_started.size(), opening.size() + 1, "the friend's lines played after the win")
	assert_eq(_finished, _started, "no beat is left half played")
	assert_true(GameState.get_flag(&"obi_friend_freed_seen"), "recorded in the save flags")
	assert_eq(_friends(dungeon), 0, "the friend is gone once it has waved goodbye")
	assert_eq(dungeon.get_state(), DungeonRun.State.EXPLORING, "the witch explores again, nothing stuck")
	assert_true(dungeon.get_world().get_door(0).is_open(), "the door is open")


func test_the_friend_stands_in_the_room_while_its_lines_play() -> void:
	var dungeon: DungeonRun = await _edge_dungeon()
	dungeon.instant = false
	StoryDirector.skip_all = false
	var guard: WorldEnemy = guard_for(dungeon.get_world(), 0)
	var fell_at: Vector3 = guard.global_position
	# Stage it as the host does for the beat, with tweens on, and check where it stands.
	var friend: FreedFriend = dungeon.get_world().stage_friend(fell_at, false)
	await friend.appear()
	assert_lt(friend.global_position.distance_to(Vector3(fell_at.x, 0.0, fell_at.z)), 0.05, "it stands where the monster fell")
	friend.farewell()
	await wait_seconds(0.2)
	assert_false(friend.is_gone(), "it waves before it leaves")
	await wait_seconds(friend.wave_hops * friend.wave_hop_seconds + friend.leave_seconds + friend.vanish_seconds + 0.5)
	assert_false(is_instance_valid(friend), "then it is gone and in nobody's way")
	StoryDirector.skip_all = true


func test_the_beats_do_not_play_again_in_the_next_run_and_a_lost_fight_frees_nobody() -> void:
	GameState.set_flag(&"obi_strange_creature_seen")
	GameState.set_flag(&"obi_friend_freed_seen")
	var dungeon: DungeonRun = await _edge_dungeon()
	var scene: CombatScene = await start_fight(dungeon, guard_for(dungeon.get_world(), 0))
	assert_true(_started.is_empty(), "spent beats stay quiet at the start")
	scene.finish(true)
	await settle_reward(dungeon, true)
	assert_true(_started.is_empty(), "and after the win; nobody hops in")
	assert_eq(_friends(dungeon), 0)


func test_a_lost_first_fight_plays_no_friend_beat_and_keeps_its_flag_unset() -> void:
	var dungeon: DungeonRun = await _edge_dungeon()
	var scene: CombatScene = await start_fight(dungeon, guard_for(dungeon.get_world(), 0))
	scene.finish(false)
	await wait_for_scene(&"bakery")
	assert_false(GameState.get_flag(&"obi_friend_freed_seen"), "nobody was freed")


func test_a_game_saved_after_the_beats_resumes_with_the_guard_gone_and_no_beat_again() -> void:
	# The real starter deck: cards made in memory have no file, so a run holding them cannot be saved.
	GameState.set_deck((load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards())
	var dungeon: DungeonRun = await _edge_dungeon()
	var scene: CombatScene = await start_fight(dungeon, guard_for(dungeon.get_world(), 0))
	scene.finish(true)
	await settle_reward(dungeon, true)
	var saved: Dictionary = dungeon._save_provider()
	assert_false(saved.has(SaveScenes.KEY_CONTINUE_AS), "the run itself can be saved")
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameStateCodec.encode(GameState)))
	assert_true((data["story_flags"] as Dictionary).has("obi_friend_freed_seen"), "the flag is in the save")
	assert_true((data["story_flags"] as Dictionary).has("obi_strange_creature_seen"))
	# Quit and Continue: the same story, the guard stays beaten, the door is open, no line plays again.
	_started.clear()
	var resumed: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved}) as DungeonRun
	await wait_for_state(resumed, [DungeonRun.State.EXPLORING, DungeonRun.State.REWARD] as Array[DungeonRun.State])
	assert_null(guard_for(resumed.get_world(), 0), "the guard stays beaten")
	assert_eq(_friends(resumed), 0)
	assert_true(_started.is_empty(), "no beat plays again")
