extends PlaythroughTest
## The level-up reveal in the dungeon with its real sequence (very short timings): the cards open for picking only
## after the last flip, and pick, skip, reroll, pause, abandon and resume never lock the run.

var map_data: DungeonMapData


func before_each() -> void:
	await super.before_each()
	MoonlightOnboarding.mark_done()  # These test the reveal's own mechanics, not the forced first offer.
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	map_data = DungeonTestSupport.load_map().duplicate() as DungeonMapData
	map_data.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)


## A dungeon in its first room with [param levels] Obi levels just gained: the reveal starts at once,
## so [param zoom_seconds] (a long ritual) has to be known here.
func _level_up(levels: int, rerolls: int = 0, zoom_seconds: float = 0.04) -> DungeonRun:
	var mods := FamiliarModifiers.new()
	mods.rerolls = rerolls
	var run: RunState = RunState.start(map_data, GameState.deck, GameState.max_health, 5, mods)
	run.enter_node(map_data.enumerate_paths()[0][0].id)
	var dungeon: DungeonRun = await open_dungeon(run)
	await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
	dungeon.get_level_reveal().settings = _quick()
	dungeon.get_level_reveal().settings.zoom_seconds = zoom_seconds
	dungeon.instant = false
	for i: int in levels:
		run.add_bones_to_next_level(dungeon.settings)
	EventBus.game_menu_closed.emit(true)
	return dungeon


## The shipped settings with every duration cut to a few hundredths of a second.
func _quick() -> LevelRevealSettings:
	var quick := LevelRevealSettings.new()
	for property: Dictionary in quick.get_property_list():
		if String(property["name"]).ends_with("_seconds"):
			quick.set(property["name"], 0.04)
	return quick


func _until_open(dungeon: DungeonRun) -> bool:
	return await wait_until(func() -> bool: return dungeon.get_reward_picker().is_open(), 6.0)


func test_cards_flip_before_the_pick_and_each_level_gets_its_own_reveal() -> void:
	var dungeon: DungeonRun = await _level_up(2)
	var picker: RewardPicker = dungeon.get_reward_picker()
	var run: RunState = dungeon.get_run()
	var deck: int = run.deck.size()
	var pending: int = run.pending_level_offers(dungeon.settings)
	assert_true(await wait_until(func() -> bool: return not picker.get_cards().is_empty(), 6.0))
	assert_true(picker.get_cards().all(func(c: RewardCard) -> bool: return not c.is_face_up()), "dealt face down")
	picker.choose(0)
	picker.skip()
	assert_eq(run.pending_level_offers(dungeon.settings), pending, "nothing can be chosen before the last flip")
	assert_true(await _until_open(dungeon))
	assert_true(picker.get_cards().all(func(c: RewardCard) -> bool: return c.is_face_up()), "every card turned")
	assert_true(dungeon.get_viewport().disable_3d, "the dungeon behind the ball is not drawn")
	var offer: Array[CardData] = picker.get_offer()
	assert_eq(offer, LevelRevealPlan.sorted(offer), "ascending rarity")
	picker.choose(0)
	assert_eq(run.deck.size(), deck + 1, "the pick joins the deck at once")
	assert_true(await wait_until(func() -> bool: return picker.is_open() and picker.get_offer() != offer, 6.0), "next level")
	picker.skip()
	assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]))
	assert_true(await wait_until(func() -> bool: return not dungeon.get_level_reveal().visible, 6.0), "the screen closes")
	assert_false(dungeon.get_viewport().disable_3d, "the dungeon is drawn again")
	assert_eq(run.pending_level_offers(dungeon.settings), 0)
	assert_eq(run.deck.size(), deck + 1, "a skip takes nothing")


func test_a_reroll_deals_again_and_spends_one() -> void:
	var dungeon: DungeonRun = await _level_up(1, 1)
	var picker: RewardPicker = dungeon.get_reward_picker()
	assert_true(await _until_open(dungeon))
	picker.reroll()
	assert_false(picker.is_open(), "closed while the new cards turn")
	assert_true(await _until_open(dungeon))
	assert_eq(dungeon.get_run().rerolls_left(), 0)
	picker.reroll()
	assert_true(picker.is_open(), "no reroll left: nothing happens")
	picker.skip()
	assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]))


func test_abandoning_mid_reveal_goes_home() -> void:
	var dungeon: DungeonRun = await _level_up(1)
	assert_true(await wait_until(func() -> bool: return dungeon.get_level_reveal().visible, 6.0))
	assert_true(dungeon.get_level_reveal().get_audio().is_ambient_playing())
	assert_true(dungeon.abandon())
	assert_false(dungeon.get_level_reveal().get_audio().is_ambient_playing(), "silent at once")
	assert_not_null(await wait_for_scene(&"bakery"))


func test_pausing_freezes_the_reveal_and_it_finishes_after() -> void:
	var dungeon: DungeonRun = await _level_up(1)
	assert_true(await wait_until(func() -> bool: return dungeon.get_level_reveal().visible, 6.0))
	get_tree().paused = true
	await get_tree().create_timer(1.0).timeout
	var open_while_paused: bool = dungeon.get_reward_picker().is_open()
	get_tree().paused = false
	assert_false(open_while_paused, "the sequence waits under the pause menu")
	assert_true(await _until_open(dungeon))


func test_the_first_ritual_ignores_taps_and_a_later_one_jumps_to_the_flips() -> void:
	for seen: bool in [false, true]:
		GameState.set_flag(LevelRevealSkip.SEEN_FLAG, seen)
		var dungeon: DungeonRun = await _level_up(1, 0, 1.5)
		var reveal: LevelReveal = dungeon.get_level_reveal()
		assert_true(await wait_until(func() -> bool: return reveal.visible, 6.0))
		var started: int = Time.get_ticks_msec()
		for i: int in 4:
			reveal.tap()
		assert_true(await _until_open(dungeon), "never locks")
		assert_eq(Time.get_ticks_msec() - started < 1200, seen, "only a later ritual is cut short")
		assert_true(GameState.get_flag(LevelRevealSkip.SEEN_FLAG), "a whole reveal counts as seen")
		dungeon.get_reward_picker().skip()
		assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]))


func test_a_later_ritual_of_the_same_run_starts_in_full_fog_again() -> void:
	var dungeon: DungeonRun = await _level_up(1)
	var reveal: LevelReveal = dungeon.get_level_reveal()
	assert_true(await _until_open(dungeon))
	assert_eq(reveal.get_fog(), 0.0, "clear once the cards lie open")
	dungeon.get_reward_picker().skip()
	assert_true(await wait_until(func() -> bool: return not reveal.visible, 6.0))
	reveal.settings.fade_in_seconds = 0.5
	dungeon.get_run().add_bones_to_next_level(dungeon.settings)
	EventBus.game_menu_closed.emit(true)
	assert_true(await wait_until(func() -> bool: return reveal.visible, 6.0))
	assert_eq(reveal.get_fog(), 1.0, "the ball is full of fog while it appears")
	assert_true(await _until_open(dungeon))
