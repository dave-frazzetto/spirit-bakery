class_name CombatSim
extends RefCounted
## Headless balance simulation: plays many seeded fights with a bot and reports the numbers.


## Plays [param fights] fights (seeds base_seed+1..base_seed+fights) of the starter-style [param deck] at full
## health. Returns {fights, wins, win_rate, avg_turns, avg_turns_won, avg_health_won, avg_hp_lost_won, median_turns,
## p25_turns, p75_turns, turn_histogram, max_turn_damage, avg_max_turn_damage, stuck} (turn and health statistics
## are over WON fights; max_turn_damage is the most damage dealt to enemies in one player turn over all fights).
static func run(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, fights: int, settings: CombatSettings = null, base_seed: int = 0, health: int = 40) -> Dictionary:
	var wins: int = 0
	var turns_total: int = 0
	var won_turns: Array[int] = []
	var health_won: int = 0
	var histogram: Dictionary[int, int] = {}
	var max_damage: int = 0
	var turn_damage_total: int = 0
	var stuck: int = 0
	var flow_sums: Dictionary = {"player_damage": 0, "ally_support": 0, "self_support": 0, "turns": 0}
	for i: int in fights:
		var rng_seed: int = base_seed + i + 1
		var f: Dictionary = play_one(deck, encounter, policy, rng_seed, rng_seed * 7919, health, health, settings)
		turns_total += int(f["turns"])
		var flow: Dictionary = f["flow"]
		for k: String in flow_sums:
			flow_sums[k] = int(flow_sums[k]) + int(flow[k])
		max_damage = maxi(max_damage, int(f["max_turn_damage"]))
		turn_damage_total += int(f["max_turn_damage"])
		if f["stuck"]:
			stuck += 1
		if f["won"]:
			wins += 1
			won_turns.append(int(f["turns"]))
			health_won += int(f["health_end"])
			histogram[int(f["turns"])] = histogram.get(int(f["turns"]), 0) + 1
	won_turns.sort()
	return {
		"fights": fights,
		"wins": wins,
		"win_rate": float(wins) / fights,
		"avg_turns": float(turns_total) / fights,
		"avg_turns_won": _mean(won_turns),
		"avg_health_won": float(health_won) / maxi(1, wins),
		"avg_hp_lost_won": float(health * wins - health_won) / maxi(1, wins),
		"median_turns": percentile(won_turns, 0.5),
		"p25_turns": percentile(won_turns, 0.25),
		"p75_turns": percentile(won_turns, 0.75),
		"turn_histogram": histogram,
		"max_turn_damage": max_damage,
		"avg_max_turn_damage": float(turn_damage_total) / fights,
		"stuck": stuck,
		"flow": flow_sums,
	}


## One seeded fight played by a bot. Returns {won, turns, health_start, health_end, hp_lost, max_turn_damage,
## stuck (the fight was still going when the bot's turn guard stopped it)}.
static func play_one(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, rng_seed: int, bot_seed: int, health: int, max_health: int, settings: CombatSettings = null) -> Dictionary:
	var req := CombatRequest.new()
	req.encounter = encounter
	req.deck = deck
	req.rng_seed = rng_seed
	req.health = health
	req.max_health = max_health
	var engine: CombatEngine = CombatEngine.from_request(req, settings)
	var bot := CombatBot.new(policy, bot_seed)
	bot.play_fight(engine)
	var won: bool = engine.outcome == CombatEngine.Outcome.WON and engine.witch.health > 0
	return {
		"won": won,
		"turns": engine.turn,
		"health_start": health,
		"health_end": engine.witch.health if won else 0,
		"hp_lost": health - engine.witch.health if won else health,
		"max_turn_damage": max_turn_damage(engine),
		"stuck": not engine.is_over(),
		"flow": damage_and_support(engine),
	}


## Damage the witch dealt to enemies on her turns (health plus block) against the support enemies gave on their
## turns: ally_support = block and heal one enemy gave ANOTHER enemy, self_support = block and heal on itself.
## turns = player turns. Rally / Swell bonuses are not counted.
static func damage_and_support(engine: CombatEngine) -> Dictionary:
	var out: Dictionary = {"player_damage": 0, "ally_support": 0, "self_support": 0, "turns": engine.turn}
	var player_turn: bool = false
	for event: CombatEvent in engine.event_log:
		match event.type:
			CombatEvent.Type.PLAYER_TURN_STARTED:
				player_turn = true
			CombatEvent.Type.ENEMY_TURN_STARTED:
				player_turn = false
			CombatEvent.Type.DAMAGE:
				if player_turn and event.target != null and not event.target.is_witch:
					out["player_damage"] = int(out["player_damage"]) + event.amount + event.blocked
			CombatEvent.Type.BLOCK_GAINED, CombatEvent.Type.HEAL:
				if not player_turn and event.target != null and not event.target.is_witch and event.source != null:
					var key: String = "self_support" if event.source == event.target else "ally_support"
					out[key] = int(out[key]) + event.amount
	return out


## Most damage (health plus block removed) dealt to enemies during one player turn, from the event log.
## Damage enemies take on their own turn (a charmed enemy's attacks) is not counted.
static func max_turn_damage(engine: CombatEngine) -> int:
	var best: int = 0
	var current: int = 0
	var player_turn: bool = false
	for event: CombatEvent in engine.event_log:
		match event.type:
			CombatEvent.Type.PLAYER_TURN_STARTED:
				player_turn = true
				current = 0
			CombatEvent.Type.ENEMY_TURN_STARTED:
				player_turn = false
			CombatEvent.Type.DAMAGE:
				if player_turn and event.target != null and not event.target.is_witch:
					current += event.amount + event.blocked
					best = maxi(best, current)
	return best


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
	return config.get_starting_cards()


## data/cards/<id>.tres (null with an error when missing).
static func load_card(id: String) -> CardData:
	var path: String = "res://data/cards/%s.tres" % id
	if not ResourceLoader.exists(path):
		push_error("CombatSim: no card %s" % path)
		return null
	return load(path) as CardData


## data/encounters/<id>.tres (null with an error when missing).
static func load_encounter(id: String) -> EncounterData:
	var path: String = "res://data/encounters/%s.tres" % id
	if not ResourceLoader.exists(path):
		push_error("CombatSim: no encounter %s" % path)
		return null
	return load(path) as EncounterData


## School by name: lullaby, sleepwalk, lucid (NONE when unknown).
static func school_of(school_name: String) -> CardData.School:
	match school_name.to_lower():
		"lullaby":
			return CardData.School.LULLABY
		"sleepwalk":
			return CardData.School.SLEEPWALK
		"lucid":
			return CardData.School.LUCID
	return CardData.School.NONE


## Reward-pool cards of [param school], best [constant CombatRunSim.REWARD_RANK] first.
static func school_cards(school: CardData.School) -> Array[CardData]:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
	var cards: Array[CardData] = []
	for card: CardData in pool.cards:
		if card != null and card.school == school and not cards.has(card):
			cards.append(card)
	cards.sort_custom(func(a: CardData, b: CardData) -> bool:
		return CombatRunSim.REWARD_RANK.get(a.display_name, 0) > CombatRunSim.REWARD_RANK.get(b.display_name, 0))
	return cards


## Deck from a spec: "starter", "starter+card_id+card_id..." (data/cards ids) or "school:<lullaby|sleepwalk|lucid>:<n>"
## (starter + the n best-ranked cards of that school; n above the school's size wraps around into duplicates).
static func parse_deck(spec: String) -> Array[CardData]:
	var deck: Array[CardData] = load_starter_deck()
	if spec.begins_with("school:"):
		var parts: PackedStringArray = spec.split(":")
		var cards: Array[CardData] = school_cards(school_of(parts[1]))
		var n: int = int(parts[2]) if parts.size() > 2 else 3
		for i: int in n:
			if not cards.is_empty():
				deck.append(cards[i % cards.size()])
		return deck
	var ids: PackedStringArray = spec.split("+")
	for i: int in range(1, ids.size()):
		var card: CardData = load_card(ids[i])
		if card != null:
			deck.append(card)
	return deck


## "4x Pinch, 3x Flour Shield, ..." in first-seen order.
static func deck_summary(deck: Array[CardData]) -> String:
	var counts: Dictionary[String, int] = {}
	var order: PackedStringArray = []
	for card: CardData in deck:
		if not counts.has(card.display_name):
			order.append(card.display_name)
		counts[card.display_name] = counts.get(card.display_name, 0) + 1
	var parts: PackedStringArray = []
	for card_name: String in order:
		parts.append("%dx %s" % [counts[card_name], card_name])
	return ", ".join(parts)


static func format(label: String, r: Dictionary) -> String:
	return "%s: fights=%d win_rate=%.1f%% turns_won median=%.1f p25=%.1f p75=%.1f avg=%.2f avg_health_when_won=%.1f hist=%s" % [
		label, r["fights"], float(r["win_rate"]) * 100.0, r["median_turns"], r["p25_turns"], r["p75_turns"], r["avg_turns_won"], r["avg_health_won"], str(r["turn_histogram"])]


## Longer report for the "fight" mode: win rate, HP lost when won, turns, max single-turn damage.
static func format_fight(label: String, r: Dictionary) -> String:
	return "%s\n  win_rate=%.1f%% (%d/%d)  avg_hp_lost_when_won=%.1f  avg_turns=%.2f (won: avg %.2f, median %.0f, p25 %.0f, p75 %.0f)\n  turn_hist(won)=%s  max_turn_damage=%d (avg of per-fight max %.1f)  stuck=%d\n  %s" % [
		label, float(r["win_rate"]) * 100.0, r["wins"], r["fights"], r["avg_hp_lost_won"], r["avg_turns"], r["avg_turns_won"],
		r["median_turns"], r["p25_turns"], r["p75_turns"], str(r["turn_histogram"]), r["max_turn_damage"], r["avg_max_turn_damage"], r["stuck"],
		format_flow(r.get("flow", {}))]


## "dmg/turn 14.2  ally support/turn 3.1 (22%)  self support/turn 1.0" from summed damage_and_support counts.
static func format_flow(flow: Dictionary) -> String:
	if flow.is_empty() or int(flow.get("turns", 0)) == 0:
		return ""
	var t: float = float(flow["turns"])
	var dmg: float = float(flow["player_damage"]) / t
	var ally: float = float(flow["ally_support"]) / t
	return "player dmg/turn %.1f  ally support/turn %.1f (%.0f%% of dmg)  self support/turn %.1f" % [dmg, ally, 100.0 * ally / maxf(1.0, dmg), float(flow["self_support"]) / t]
