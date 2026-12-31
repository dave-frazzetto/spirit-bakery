extends PlaythroughTest
## The debug menu's contract with the live dungeon (ADR debug-menu-reaches-the-live-run-through-a-core-contract) and
## the gathering spots of the perk rooms. Rooms come from the shipped data; expectations are derived from the room.

var map_data: DungeonMapData


func before_each() -> void:
	await super.before_each()
	GameState.set_deck(DungeonTestSupport.make_deck(6))
	map_data = DungeonTestSupport.load_map(DungeonTestSupport.seed_with([MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP] as Array[MapNodeData.Kind])).duplicate() as DungeonMapData
	map_data.reward_pool = DungeonTestSupport.make_pool(4, 3, 4)


func _run_at(kind: MapNodeData.Kind) -> RunState:
	var run: RunState = RunState.start(map_data, GameState.deck, GameState.max_health, 5)
	for path: Array in map_data.enumerate_paths():
		var ids: Array = []
		var found: bool = false
		for entry: Variant in path:
			var node: MapNodeData = entry as MapNodeData
			ids.append(node.id)
			if node.kind == kind and not node.is_final and node.level > 1:
				found = true
				break
		if found:
			for id: StringName in ids:
				run.enter_node(id)
			return run
	fail_test("no node of that kind on the map")
	return run


func test_perk_rooms_have_gathering_spots_that_feed_the_pantry() -> void:
	for kind: MapNodeData.Kind in [MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.CAULDRON, MapNodeData.Kind.ALTAR,
			MapNodeData.Kind.SHOP]:
		GameState.ingredients = {}
		var dungeon: DungeonRun = await open_dungeon(_run_at(kind))
		var spots: Array[GatheringSpot] = dungeon.get_world().get_gathering_spots()
		assert_false(spots.is_empty(), "room of kind %d has a gathering spot" % kind)
		var got: Dictionary[StringName, int] = harvest_all(dungeon)
		assert_false(got.is_empty())
		assert_eq(GameState.ingredients, got, "gathered ingredients reach GameState")
		for id: StringName in got:
			assert_ne(id, &"substance")
		dungeon.queue_free()
		await get_tree().process_frame


func test_a_live_run_is_registered_and_edited_through_the_contract() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var control: LiveRunControl = LiveSession.run
	assert_not_null(control, "the run registers itself")
	var run: RunState = dungeon.get_run()
	var persistent: Array[CardData] = GameState.deck.duplicate()
	var cards: Array[CardData] = control.get_deck()
	cards.append(DungeonTestSupport.make_card("Debug card"))
	control.set_deck(cards)
	assert_eq(run.deck.size(), persistent.size() + 1)
	assert_eq(GameState.deck, persistent, "the persistent deck is untouched")
	var before_max: int = run.max_health
	control.set_base_max_health(before_max + 10)
	assert_eq(run.max_health, before_max + 10)
	assert_eq(run.health, before_max + 10)
	control.refresh_familiar_modifiers()
	assert_true(control.can_set_health())
	dungeon.queue_free()
	await get_tree().process_frame
	assert_null(LiveSession.run, "leaving the run unregisters it")


func test_zero_run_hp_ends_the_run_like_a_lost_fight_when_the_menu_closes() -> void:
	watch_signals(EventBus)
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var run: RunState = dungeon.get_run()
	LiveSession.run.set_health(0)
	assert_false(run.ended, "nothing happens while the menu is open")
	EventBus.game_menu_closed.emit(true)
	assert_not_null(await wait_for_scene(&"bakery"), "the run goes home")
	assert_true(run.ended)
	assert_false(run.won)
	assert_signal_emitted_with_parameters(EventBus, "run_ended", [false])


func test_leaving_through_the_menu_does_not_lose_a_zero_hp_run() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var run: RunState = dungeon.get_run()
	LiveSession.run.set_health(0)
	EventBus.game_menu_closed.emit(false)
	await get_tree().process_frame
	assert_false(run.ended, "leaving is not resuming: the loss does not play")


func test_base_max_hp_round_trip_does_not_double_count_the_stars() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var control: LiveRunControl = LiveSession.run
	var run: RunState = dungeon.get_run()
	var persistent: int = GameState.max_health
	var max_before: int = run.max_health
	control.set_base_max_health(control.get_base_max_health())
	assert_eq(run.max_health, max_before, "setting the shown base again changes nothing")
	assert_eq(GameState.max_health, persistent)


func test_live_fight_hp_is_set_through_the_contract_and_zero_loses() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var scene: CombatScene = await start_fight(dungeon, first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL))
	assert_not_null(scene)
	var fight: LiveFightControl = LiveSession.active_fight()
	assert_not_null(fight, "the fight registers itself")
	assert_false(dungeon.can_edit_run_health(), "the run's HP is the fight's while it lasts")
	fight.set_health(5)
	assert_eq(scene.get_engine().witch.health, 5)
	fight.set_health(0)
	assert_true(scene.get_engine().is_over())
	EventBus.game_menu_closed.emit(true)
	assert_not_null(await wait_for_scene(&"bakery"), "the lost fight goes home")
	assert_null(LiveSession.active_fight())


func test_debug_win_ends_the_live_fight_as_won_when_the_menu_closes() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var enemy: WorldEnemy = first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL)
	var scene: CombatScene = await start_fight(dungeon, enemy)
	assert_not_null(scene)
	assert_eq(LiveSession.run.remove_room_enemies(), -1, "no clearing the room during a fight")
	LiveSession.active_fight().win()
	assert_null(LiveSession.active_fight(), "the fight is over")
	EventBus.game_menu_closed.emit(true)
	await settle_reward(dungeon)
	assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]))
	assert_false(dungeon.get_run().ended)
	assert_gt(dungeon.get_run().bones, 0, "a won fight pays its bones")
	assert_false(dungeon.get_world().get_enemies().has(enemy))


## The final boss, won at once in phase one, stunned, with its eye out and after the eye's death: Obi is always back.
func test_debug_win_ends_the_two_phase_boss_in_every_stage() -> void:
	for stage: int in 4:
		var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
		var enemy: WorldEnemy = first_enemy(dungeon.get_world(), RoomRules.Role.OPTIONAL)
		enemy.encounter = load("res://data/encounters/abyss_devourer.tres") as EncounterData
		var scene: CombatScene = await start_fight(dungeon, enemy)
		var engine: CombatEngine = scene.get_engine()
		var body: Combatant = engine.enemies[0]
		var obi: PlaceholderBillboard = (dungeon.get_world().get_obi() as WorldObi).get_visual()
		var ctx := EffectContext.new(engine, engine.witch, Targeting.Rule.OPPONENT_FRONT)
		if stage >= 1:
			ctx.lose_health(body, body.health / 2 + 1)
			assert_true(body.stunned)
		if stage >= 2:
			scene.end_turn()
			if scene.is_animating():
				await scene.playback_finished
			assert_eq(engine.enemies.size(), 2)
			assert_true(obi.is_dead(), "swallowed")
			assert_true(scene.get_moonlight_meter().is_spend_locked())
		if stage >= 3:
			ctx.lose_health(engine.enemies[0], 9999)
		LiveSession.active_fight().win()
		EventBus.game_menu_closed.emit(true)
		await settle_reward(dungeon)
		assert_true(await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State]), "stage %d" % stage)
		assert_false(dungeon.get_world().get_enemies().has(enemy))
		assert_false(obi.is_dead(), "Obi is back (stage %d)" % stage)


func test_removing_the_room_s_enemies_opens_its_doors_without_rewards() -> void:
	var dungeon: DungeonRun = await open_dungeon(_run_at(MapNodeData.Kind.CAMPFIRE))
	var world: RoomWorld = dungeon.get_world()
	var bones: int = dungeon.get_run().bones
	var count: int = world.get_enemies().size()
	assert_gt(count, 0)
	assert_eq(LiveSession.run.remove_room_enemies(), count)
	assert_true(world.get_enemies().is_empty())
	assert_eq(world.get_rules().get_living_count(), 0)
	for door: ExitDoor in world.get_doors():
		if door.is_used():
			assert_true(world.get_rules().is_door_open(door.slot))
	assert_eq(dungeon.get_run().bones, bones)
	assert_eq((world.snapshot_state()["defeated"] as Array).size(), count, "a save keeps them gone")
