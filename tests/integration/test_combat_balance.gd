extends GutTest
## The bots and sims behind the balance numbers work on the real content: fights end, bots play fair, runs report
## progress. Win rates and turn counts are NOT asserted here (they change with every tuning pass); measure them with
## `godot --headless --path . -s tests/support/run_combat_sim.gd -- <fight|run> <strong|greedy|random> <n> [offset]`
## and record them in docs/adr/combat-and-run-balance-*.

const STRONG_FIGHTS := 8
const RANDOM_FIGHTS := 50


func _enc() -> EncounterData:
	return load("res://data/encounters/abyss_trio.tres") as EncounterData


func test_strong_and_random_bots_finish_their_fights() -> void:
	for policy: CombatBot.Policy in [CombatBot.Policy.STRONG, CombatBot.Policy.RANDOM]:
		var count: int = STRONG_FIGHTS if policy == CombatBot.Policy.STRONG else RANDOM_FIGHTS
		var result: Dictionary = CombatSim.run(CombatSim.load_starter_deck(), _enc(), policy, count, CombatSettings.new())
		gut.p(CombatSim.format(CombatBot.Policy.keys()[policy], result))
		assert_between(float(result["win_rate"]), 0.0, 1.0)
		assert_lt(float(result["avg_turns"]), 40.0, "%s fights end" % CombatBot.Policy.keys()[policy])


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


## Every encounter, so new enemy traits (Spores, phase two, reactive block) meet every card.
func test_many_random_fights_with_all_cards_never_error_or_hang() -> void:
	var deck: Array[CardData] = []
	for f: String in ResourceLoader.list_directory("res://data/cards"):
		if f.ends_with(".tres"):
			deck.append(load("res://data/cards/" + f) as CardData)
	for f: String in ResourceLoader.list_directory("res://data/encounters"):
		if not f.ends_with(".tres"):
			continue
		var enc: EncounterData = load("res://data/encounters/" + f) as EncounterData
		var result: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.RANDOM, 6, CombatSettings.new())
		assert_lt(result["avg_turns"], 40.0, "%s: fights end" % f)
