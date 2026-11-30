class_name CombatSim
extends RefCounted
## Headless balance simulation: plays many seeded fights with a bot and reports the numbers.


## Plays [param fights] fights (seeds 1..fights). Returns {fights, win_rate, avg_turns, avg_turns_won,
## avg_health_won, loss_turns, turn_histogram}.
static func run(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, fights: int, settings: CombatSettings = null, base_seed: int = 0) -> Dictionary:
	var wins: int = 0
	var turns_total: int = 0
	var turns_won: int = 0
	var health_won: int = 0
	var histogram: Dictionary[int, int] = {}
	for i: int in fights:
		var rng_seed: int = base_seed + i + 1
		var req := CombatRequest.new()
		req.encounter = encounter
		req.deck = deck
		req.rng_seed = rng_seed
		var engine: CombatEngine = CombatEngine.from_request(req, settings)
		var bot := CombatBot.new(policy, rng_seed * 7919)
		bot.play_fight(engine)
		turns_total += engine.turn
		if engine.outcome == CombatEngine.Outcome.WON:
			wins += 1
			turns_won += engine.turn
			health_won += engine.witch.health
			histogram[engine.turn] = histogram.get(engine.turn, 0) + 1
	return {
		"fights": fights,
		"win_rate": float(wins) / fights,
		"avg_turns": float(turns_total) / fights,
		"avg_turns_won": float(turns_won) / maxi(1, wins),
		"avg_health_won": float(health_won) / maxi(1, wins),
		"turn_histogram": histogram,
	}


static func load_starter_deck() -> Array[CardData]:
	var config: NewGameConfig = load("res://data/new_game.tres") as NewGameConfig
	return config.starting_deck.duplicate()


static func format(label: String, r: Dictionary) -> String:
	return "%s: fights=%d win_rate=%.1f%% avg_turns=%.2f avg_turns_when_won=%.2f avg_health_when_won=%.1f turns_hist=%s" % [
		label, r["fights"], float(r["win_rate"]) * 100.0, r["avg_turns"], r["avg_turns_won"], r["avg_health_won"], str(r["turn_histogram"])]
