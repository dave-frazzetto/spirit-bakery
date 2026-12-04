extends PlaythroughTest
## The prologue (PRD `prologue`): New Game -> prologue (a DungeonRun in prologue mode) -> fall, arrival line,
## ambush near the door, fight -> fade + flashback text -> intro. Lost, won and skipped all end at the intro,
## and nothing persistent changes. Fight results are forced (the flow is under test, not balance).

var played: Array[StringName] = []


func before_each() -> void:
	await super.before_each()
	played = []
	DialogueManager.timeline_started.connect(_on_timeline_started)


func after_each() -> void:
	DialogueManager.timeline_started.disconnect(_on_timeline_started)
	await super.after_each()


func _on_timeline_started(timeline: StringName) -> void:
	played.append(timeline)


func _open_prologue() -> DungeonRun:
	var prologue: DungeonRun = await route(&"prologue", {DungeonRun.KEY_INSTANT: true}) as DungeonRun
	assert_not_null(prologue)
	return prologue


## Walks the witch next to the hidden guard and returns the combat overlay the ambush opens.
func _spring_ambush(prologue: DungeonRun) -> CombatScene:
	assert_true(await wait_for_state(prologue, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]), "the witch walks after the arrival line")
	var world: RoomWorld = prologue.get_world()
	var guard: WorldEnemy = guard_for(world, 0)
	assert_not_null(guard, "door 0 has the hidden guard")
	if guard == null:
		return null
	assert_false(guard.visible, "the enemy is not visible beforehand")
	assert_true(world.is_ambush_pending(guard))
	skip_grace(prologue)
	world.teleport_witch(guard.global_position + Vector3(0, 0, prologue.prologue.ambush_radius * 0.6))
	assert_true(await wait_for_state(prologue, [DungeonRun.State.COMBAT] as Array[DungeonRun.State]), "the ambush starts the fight")
	assert_true(guard.visible, "the enemy appeared")
	var scene: CombatScene = prologue.get_combat_overlay() as CombatScene
	assert_not_null(scene)
	if scene != null:
		await scene.wait_until_idle()
	return scene


func test_new_game_starts_the_prologue_with_its_own_deck_and_health() -> void:
	watch_signals(EventBus)
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	var prologue: DungeonRun = await wait_for_scene(&"prologue") as DungeonRun
	assert_not_null(prologue, "New Game opens the prologue")
	if prologue == null:
		return
	assert_true(prologue.is_prologue())
	var settings: PrologueSettings = prologue.prologue
	var run: RunState = prologue.get_run()
	assert_eq(run.deck, settings.deck.cards, "the prologue deck")
	assert_eq(run.max_health, GameState.max_health, "normal max health")
	assert_eq(run.health, mini(settings.start_health, GameState.max_health), "starts hurt")
	assert_false(prologue.get_hud().get_node("TopBar").visible, "no deck / abandon / map bar in the prologue")
	assert_false(prologue.toggle_overview(), "no map")
	assert_false(prologue.toggle_inventory(), "no inventory")
	assert_false(prologue.abandon(), "no abandon")
	assert_signal_not_emitted(EventBus, "run_started")
	prologue.skip_prologue()


func test_lost_fight_plays_the_witch_line_then_the_flashback_and_the_intro() -> void:
	watch_signals(EventBus)
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	var prologue: DungeonRun = await _open_prologue()
	var defeat_line: StringName = prologue.prologue.defeat_timeline
	var scene: CombatScene = await _spring_ambush(prologue)
	assert_true(played.has(prologue.prologue.arrival_timeline), "arrival line played")
	assert_false(scene.get(&"_sequence_tip") as bool, "no sequence tip in the prologue")
	var routed: Array[StringName] = []
	SceneRouter.scene_changed.connect(func(id: StringName) -> void: routed.append(id), CONNECT_ONE_SHOT)
	scene.finish(false)
	assert_not_null(await wait_for_scene(&"bakery"), "the intro hands over to the bakery")
	assert_eq(routed, [&"intro"] as Array[StringName], "the lost fight ends at the intro")
	assert_true(played.has(defeat_line), "the witch's line")
	assert_false(played.has(&"obi_defeat"), "Obi's defeat line does not play")
	assert_signal_not_emitted(EventBus, "run_ended")
	assert_signal_not_emitted(EventBus, "run_started")
	assert_eq(GameState.deck, deck_before, "the persistent deck is untouched")
	assert_true(GameState.ingredients.is_empty(), "nothing gathered or won")


func test_won_fight_goes_straight_to_the_intro_without_rewards() -> void:
	watch_signals(EventBus)
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	var prologue: DungeonRun = await _open_prologue()
	var defeat_line: StringName = prologue.prologue.defeat_timeline
	var scene: CombatScene = await _spring_ambush(prologue)
	var routed: Array[StringName] = []
	SceneRouter.scene_changed.connect(func(id: StringName) -> void: routed.append(id), CONNECT_ONE_SHOT)
	scene.finish(true)
	assert_false(prologue.get_reward_picker().visible, "no card offer")
	assert_eq(prologue.get_run().bones, 0, "no bones")
	assert_not_null(await wait_for_scene(&"bakery"), "the intro hands over to the bakery")
	assert_eq(routed, [&"intro"] as Array[StringName], "the won fight ends at the intro")
	assert_false(played.has(defeat_line), "no witch line after a win")
	assert_signal_not_emitted(EventBus, "run_ended")
	assert_eq(GameState.deck, deck_before)
	assert_true(GameState.ingredients.is_empty(), "no substance")


func test_skip_during_the_fight_drops_it_and_routes_once_to_the_intro() -> void:
	var prologue: DungeonRun = await _open_prologue()
	var scene: CombatScene = await _spring_ambush(prologue)
	var routed: Array[StringName] = []
	var record: Callable = func(id: StringName) -> void: routed.append(id)
	SceneRouter.scene_changed.connect(record)
	press(prologue, "PrologueSkipButton")
	prologue.skip_prologue()
	assert_true(prologue.is_flashback_visible(), "the flashback text shows")
	await wait_process_frames(2)
	assert_false(is_instance_valid(scene), "the combat overlay is gone")
	# Dialogue is skipped in tests, so the intro hands over to the bakery at once.
	assert_not_null(await wait_for_scene(&"bakery"))
	SceneRouter.scene_changed.disconnect(record)
	assert_eq(routed, [&"intro", &"bakery"] as Array[StringName], "the prologue routed once, to the intro")


func test_skip_at_the_start_reaches_the_intro_and_then_the_bakery() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	var prologue: DungeonRun = await wait_for_scene(&"prologue") as DungeonRun
	assert_not_null(prologue)
	if prologue == null:
		return
	assert_true(prologue.get_node("%PrologueSkipButton").visible, "Skip is shown")
	prologue.instant = true
	var routed: Array[StringName] = []
	var record: Callable = func(id: StringName) -> void: routed.append(id)
	SceneRouter.scene_changed.connect(record)
	press(prologue, "PrologueSkipButton")
	assert_not_null(await wait_for_scene(&"bakery"), "the intro then hands over to the bakery")
	SceneRouter.scene_changed.disconnect(record)
	assert_eq(routed, [&"intro", &"bakery"] as Array[StringName], "Skip goes to the intro")
