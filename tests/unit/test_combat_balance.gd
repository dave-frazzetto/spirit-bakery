extends GutTest
## Quick balance guard for the starter deck vs abyss_trio (SDD 7.11: challenging, about 4 to 5 turns if
## played well, losable). The thorough numbers (hundreds of fights, whole runs) come from
## `godot --headless --path . -s tests/support/run_combat_sim.gd -- <fight|run> <strong|greedy|random> <n> [offset]`
## and are recorded in docs/adr/combat-and-run-balance-*. These checks use few fixed seeds and loose bounds so they
## stay fast and deterministic.

const STRONG_FIGHTS := 8
const RANDOM_FIGHTS := 50


func _enc() -> EncounterData:
	return load("res://data/encounters/abyss_trio.tres") as EncounterData


func test_strong_bot_usually_wins_in_about_five_turns() -> void:
	var result: Dictionary = CombatSim.run(CombatSim.load_starter_deck(), _enc(), CombatBot.Policy.STRONG, STRONG_FIGHTS, CombatSettings.new())
	gut.p(CombatSim.format("STRONG", result))
	assert_gte(result["win_rate"], 0.75, "a good player usually wins")
	assert_lte(result["median_turns"], 6.0, "in about 4 to 6 turns")
	# No lower bound on the turn count for now: free-mixing sequence combinations made fights shorter and the
	# designer's balance pass is still to come (PRD sequence-combinations, non-goals).


func test_careless_random_bot_almost_never_wins() -> void:
	var result: Dictionary = CombatSim.run(CombatSim.load_starter_deck(), _enc(), CombatBot.Policy.RANDOM, RANDOM_FIGHTS, CombatSettings.new())
	gut.p(CombatSim.format("RANDOM", result))
	assert_lte(result["win_rate"], 0.1, "careless play loses")


func test_strong_bot_does_not_modify_or_peek_at_the_real_fight() -> void:
	var req := CombatRequest.new()
	req.encounter = _enc()
	req.deck = CombatSim.load_starter_deck()
	req.rng_seed = 5
	var engine: CombatEngine = CombatEngine.from_request(req)
	var draw_before: Array[CardData] = engine.draw_pile.duplicate()
	var state_before: int = engine.rng.state
	var planner := CombatPlanner.new()
	var plan: Array[Dictionary] = planner.plan(engine, RandomNumberGenerator.new())
	assert_eq(engine.draw_pile, draw_before, "planning leaves the real draw pile alone")
	assert_eq(engine.rng.state, state_before, "and the real RNG")
	assert_eq(engine.turn, 1)
	assert_false(plan.is_empty(), "a fresh hand always has something worth doing")


func test_a_run_plays_three_fights_and_reports_progress() -> void:
	var result: Dictionary = CombatRunSim.run(CombatBot.Policy.GREEDY, 2, 2)
	assert_eq(result["runs"], 2)
	assert_eq(result["reached"][0], 2, "every run starts the first fight")
	assert_true(result["reached"][1] <= 2 and result["reached"][2] <= result["reached"][1])


func test_reward_choice_takes_the_best_ranked_card() -> void:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
	for card: CardData in pool.cards:
		assert_true(CombatRunSim.REWARD_RANK.has(card.display_name), "%s has a rank" % card.display_name)
	var offer: Array[CardData] = [pool.cards[0], pool.cards[1], pool.cards[2]]
	var best: CardData = CombatRunSim.best_of(offer)
	for card: CardData in offer:
		assert_gte(CombatRunSim.REWARD_RANK[best.display_name], CombatRunSim.REWARD_RANK[card.display_name])


func test_many_random_fights_with_all_cards_never_error_or_hang() -> void:
	var deck: Array[CardData] = []
	for f: String in ResourceLoader.list_directory("res://data/cards"):
		if f.ends_with(".tres"):
			deck.append(load("res://data/cards/" + f) as CardData)
	var result: Dictionary = CombatSim.run(deck, _enc(), CombatBot.Policy.RANDOM, 40, CombatSettings.new())
	assert_lt(result["avg_turns"], 40.0, "fights end")
