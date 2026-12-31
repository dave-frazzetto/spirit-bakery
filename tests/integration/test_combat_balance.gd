extends GutTest
## The bots and sims behind the balance numbers work on the real content: fights end, bots play fair, runs report
## progress. Win rates and turn counts are NOT asserted here (they change with every tuning pass); measure them with
## `godot --headless --path . -s tests/support/run_combat_sim.gd -- <fight|run> <strong|greedy|random> <n> [offset]`
## and record them in docs/adr/combat-and-run-balance-*. The difficulty of the real map (share of combat nodes cleared)
## comes from `tests/support/run_route_sim.gd` (FR-34).

const STRONG_FIGHTS := 8
const RANDOM_FIGHTS := 50


func _enc() -> EncounterData:
	return load("res://data/encounters/mite_pair.tres") as EncounterData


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


func test_rarest_pick_takes_a_card_of_the_highest_offered_rarity() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var offer: Array[CardData] = []
	for rarity: CardData.Rarity in [CardData.Rarity.COMMON, CardData.Rarity.RARE, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE]:
		var card := CardData.new()
		card.rarity = rarity
		offer.append(card)
	for i: int in 20:
		assert_eq(CombatRunSim.pick_from(offer, "rarest", rng).rarity, CardData.Rarity.RARE)
	assert_eq(CombatRunSim.pick_from(offer, "first", rng), offer[0])
	assert_true(offer.has(CombatRunSim.pick_from(offer, "random", rng)))
	assert_null(CombatRunSim.pick_from([] as Array[CardData], "rarest", rng))


## Every encounter, so new enemy traits (Spores, phase two, reactive block) meet every card.
func test_many_random_fights_with_all_cards_never_error_or_hang() -> void:
	var deck: Array[CardData] = []
	for dir: String in ["res://data/cards", "res://data/cards/tokens"]:
		for f: String in ResourceLoader.list_directory(dir):
			if f.ends_with(".tres"):
				deck.append(load(dir.path_join(f)) as CardData)
	for f: String in ResourceLoader.list_directory("res://data/encounters"):
		if not f.ends_with(".tres"):
			continue
		var enc: EncounterData = load("res://data/encounters/" + f) as EncounterData
		# A random bot may never break a mending, shielded enemy without Moonlight (its turn guard stops it), so only
		# "no card errors or hangs a fight" is asserted for it: the run finishes every fight it starts.
		var random_run: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.RANDOM, 6, CombatSettings.new())
		assert_eq(int(random_run["fights"]), 6, "%s: every random fight returns" % f)
		# A bot that spends its cards on purpose always ends a fight (Moonlight breaks a mending or shielded enemy).
		var greedy_run: Dictionary = CombatSim.run(deck, enc, CombatBot.Policy.GREEDY, 4, CombatSettings.new())
		assert_eq(int(greedy_run["stuck"]), 0, "%s: a greedy bot with every card ends every fight" % f)


func test_wanted_pick_takes_the_first_wanted_card_offered_else_the_rarest() -> void:
	var rng := RandomNumberGenerator.new()
	var pool: Array[CardData] = (load("res://data/dungeon/reward_pool.tres") as RewardPool).available_cards()
	var offer: Array[CardData] = pool.slice(0, 3)
	CombatRunSim.wanted_cards = ["not_a_card", offer[2].resource_path.get_file().get_basename(), offer[0].resource_path.get_file().get_basename()]
	assert_eq(CombatRunSim.pick_from(offer, "wanted", rng), offer[2])
	CombatRunSim.wanted_cards = []
	var rarest: int = offer.map(func(c: CardData) -> int: return int(c.rarity)).max()
	assert_eq(int(CombatRunSim.pick_from(offer, "wanted", rng).rarity), rarest)


## The boss's reference decks (docs/balance/boss.md) hold only cards a run can have: the starter deck's and the reward pool's.
func test_reference_decks_are_decks_a_run_can_build() -> void:
	var allowed: Array[CardData] = (load("res://data/dungeon/reward_pool.tres") as RewardPool).available_cards()
	allowed.append_array(CombatSim.load_starter_deck())
	for id: String in ["day6_tempt", "day6_block", "day6_attack"]:
		var deck: Array[CardData] = CombatSim.parse_deck(id)
		assert_false(deck.is_empty(), id)
		for card: CardData in deck:
			assert_true(allowed.has(card), "%s: %s" % [id, card.display_name])
