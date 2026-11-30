class_name CombatSim
extends RefCounted
## Headless balance simulation: plays many seeded fights with a bot and reports the numbers.


## Plays [param fights] fights (seeds base_seed+1..base_seed+fights) of the starter-style [param deck] at full
## health. Returns {fights, win_rate, avg_turns, avg_turns_won, avg_health_won, median_turns, p25_turns,
## p75_turns, turn_histogram} (turn statistics are over WON fights).
static func run(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, fights: int, settings: CombatSettings = null, base_seed: int = 0, health: int = 40) -> Dictionary:
	var wins: int = 0
	var turns_total: int = 0
	var won_turns: Array[int] = []
	var health_won: int = 0
	var histogram: Dictionary[int, int] = {}
	for i: int in fights:
		var rng_seed: int = base_seed + i + 1
		var req := CombatRequest.new()
		req.encounter = encounter
		req.deck = deck
		req.rng_seed = rng_seed
		req.health = health
		req.max_health = health
		var engine: CombatEngine = CombatEngine.from_request(req, settings)
		var bot := CombatBot.new(policy, rng_seed * 7919)
		bot.play_fight(engine)
		turns_total += engine.turn
		if engine.outcome == CombatEngine.Outcome.WON:
			wins += 1
			won_turns.append(engine.turn)
			health_won += engine.witch.health
			histogram[engine.turn] = histogram.get(engine.turn, 0) + 1
	won_turns.sort()
	return {
		"fights": fights,
		"win_rate": float(wins) / fights,
		"avg_turns": float(turns_total) / fights,
		"avg_turns_won": _mean(won_turns),
		"avg_health_won": float(health_won) / maxi(1, wins),
		"median_turns": percentile(won_turns, 0.5),
		"p25_turns": percentile(won_turns, 0.25),
		"p75_turns": percentile(won_turns, 0.75),
		"turn_histogram": histogram,
	}


static func _mean(values: Array[int]) -> float:
	if values.is_empty():
		return 0.0
	var total: int = 0
	for v: int in values:
		total += v
	return float(total) / values.size()


## Percentile of a SORTED array (nearest rank); 0 when empty.
static func percentile(sorted_values: Array[int], fraction: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index: int = clampi(int(ceil(fraction * sorted_values.size())) - 1, 0, sorted_values.size() - 1)
	return float(sorted_values[index])


static func load_starter_deck() -> Array[CardData]:
	var config: NewGameConfig = load("res://data/new_game.tres") as NewGameConfig
	return config.starting_deck.duplicate()


static func format(label: String, r: Dictionary) -> String:
	return "%s: fights=%d win_rate=%.1f%% turns_won median=%.1f p25=%.1f p75=%.1f avg=%.2f avg_health_when_won=%.1f hist=%s" % [
		label, r["fights"], float(r["win_rate"]) * 100.0, r["median_turns"], r["p25_turns"], r["p75_turns"], r["avg_turns_won"], r["avg_health_won"], str(r["turn_histogram"])]
