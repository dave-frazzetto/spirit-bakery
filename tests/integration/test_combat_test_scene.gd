extends RoutedTest
## The combat test scene lists encounters and decks, starts the picked fight and shows the result.

const K = preload("res://tests/support/combat_test_kit.gd")
const D = preload("res://tests/support/combat_scene_driver.gd")


func test_lists_encounters_and_decks_and_starts_a_fight() -> void:
	var picker_scene: Node = await route(&"combat_test")
	var encounters: OptionButton = picker_scene.get_node("%EncounterPicker") as OptionButton
	var decks: OptionButton = picker_scene.get_node("%DeckPicker") as OptionButton
	assert_gt(encounters.item_count, 0, "encounters found in data/encounters")
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	var presets: int = 0
	for file_name: String in DirAccess.get_files_at("res://data/decks"):
		if file_name.ends_with(".tres") and load("res://data/decks".path_join(file_name)) != config.starting_deck:
			presets += 1
	assert_eq(decks.item_count, 2 + presets, "starter deck, all cards and the presets in data/decks")
	var starter_size: int = config.get_starting_cards().size()
	assert_eq(picker_scene.call(&"get_selected_deck").size(), starter_size, "starter deck")
	decks.select(1)
	var card_files: int = 0
	for file_name: String in DirAccess.get_files_at("res://data/cards"):
		if file_name.ends_with(".tres") and not (load("res://data/cards".path_join(file_name)) as CardData).hidden:
			card_files += 1
	assert_eq(picker_scene.call(&"get_selected_deck").size(), card_files, "every visible card file once")
	if presets > 0:
		decks.select(2)
		assert_gt(picker_scene.call(&"get_selected_deck").size(), 0, "a preset deck")
	decks.select(0)
	(picker_scene.get_node("%SeedBox") as SpinBox).value = 7
	var picked: EncounterData = picker_scene.call(&"get_selected_encounter") as EncounterData
	press(picker_scene, "StartButton")
	var combat: CombatScene = await wait_for_scene(&"combat") as CombatScene
	assert_not_null(combat)
	var engine: CombatEngine = combat.get_engine()
	assert_eq(engine.encounter, picked, "the picked encounter")
	assert_eq(engine.enemies.size(), picked.enemies.size())
	assert_eq(engine.draw_pile.size() + engine.hand.size(), starter_size)
	combat.set_instant(true)
	combat.auto_return = false
	await combat.wait_until_idle()
	combat.finish(false)
	var back: Node = await wait_for_scene(&"combat_test")
	assert_not_null(back)
	var info: Label = back.get_node("%Info") as Label
	assert_string_contains(info.text, "DEFEAT")


func test_combat_test_returns_the_result_of_a_won_fight() -> void:
	var picker_scene: Node = await route(&"combat_test")
	(picker_scene.get_node("%DeckPicker") as OptionButton).select(1)
	(picker_scene.get_node("%HealthBox") as SpinBox).value = 999
	(picker_scene.get_node("%SeedBox") as SpinBox).value = 2
	press(picker_scene, "StartButton")
	var combat: CombatScene = await wait_for_scene(&"combat") as CombatScene
	combat.set_instant(true)
	await combat.wait_until_idle()
	D.play_until_over(combat, 80)
	assert_true(combat.get_engine().is_over())
	var back: Node = await wait_for_scene(&"combat_test", 400)
	assert_not_null(back)
	var result: CombatResult = SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	assert_not_null(result)
	assert_true(result.won, "999 health with every card wins")
	assert_string_contains((back.get_node("%Info") as Label).text, "VICTORY")
