extends GutTest
## Quick balance guard for the starter deck vs abyss_trio. The full report is
## `godot --headless --path . -s tests/support/run_combat_sim.gd -- 100 300` (see docs/adr).

const GREEDY_FIGHTS := 8
const RANDOM_FIGHTS := 60


func test_good_bot_usually_wins_in_about_five_to_seven_turns() -> void:
	var deck: Array[CardData] = CombatSim.load_starter_deck()
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var result: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.GREEDY, GREEDY_FIGHTS, CombatSettings.new())
	gut.p(CombatSim.format("GREEDY", result))
	assert_gte(result["win_rate"], 0.6, "a good player usually wins")
	assert_lte(result["avg_turns_won"], 8.0, "and quickly")
	assert_gte(result["avg_turns_won"], 3.0)


func test_careless_random_bot_usually_loses() -> void:
	var deck: Array[CardData] = CombatSim.load_starter_deck()
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var result: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.RANDOM, RANDOM_FIGHTS, CombatSettings.new())
	gut.p(CombatSim.format("RANDOM", result))
	assert_lte(result["win_rate"], 0.4, "careless play loses often")


func test_many_random_fights_with_all_cards_never_error_or_hang() -> void:
	var deck: Array[CardData] = []
	for f: String in ResourceLoader.list_directory("res://data/cards"):
		if f.ends_with(".tres"):
			deck.append(load("res://data/cards/" + f) as CardData)
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var result: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.RANDOM, 40, CombatSettings.new())
	assert_lt(result["avg_turns"], 40.0, "fights end")
