class_name CombatSim
extends RefCounted
## Headless balance simulation: plays many seeded fights with a bot and reports the numbers.


## Plays [param fights] fights (seeds base_seed+1..base_seed+fights) of [param deck], starting at [param health] of
## [param max_health] (0: the same as [param health]) with the stars' bonuses in [param passives] (null: none). Returns
## {fights, wins, win_rate, avg_turns, avg_turns_won, avg_health_won, avg_hp_lost_won, median_turns,
## p25_turns, p75_turns, turn_histogram, max_turn_damage, avg_max_turn_damage, stuck, flow, moon, phases} (turn and health
## statistics are over WON fights; max_turn_damage is the most damage dealt to enemies in one player turn over all fights;
## phases sums [method phase_stats]).
static func run(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, fights: int, settings: CombatSettings = null,
		base_seed: int = 0, health: int = 40, max_health: int = 0, passives: WitchPassives = null) -> Dictionary:
	var wins: int = 0
	var turns_total: int = 0
	var won_turns: Array[int] = []
	var health_won: int = 0
	var histogram: Dictionary[int, int] = {}
	var max_damage: int = 0
	var turn_damage_total: int = 0
	var stuck: int = 0
	var flow_sums: Dictionary = {"player_damage": 0, "ally_support": 0, "self_support": 0, "turns": 0}
	var moon_sums: Dictionary = {}
	var phase_sums: Dictionary = {}
	for i: int in fights:
		var rng_seed: int = base_seed + i + 1
		var f: Dictionary = play_one(deck, encounter, policy, rng_seed, rng_seed * 7919, health, max_health if max_health > 0 else health, settings, passives)
		turns_total += int(f["turns"])
		var flow: Dictionary = f["flow"]
		for k: String in flow_sums:
			flow_sums[k] = int(flow_sums[k]) + int(flow[k])
		var moon: Dictionary = f["moon"]
		for k: String in moon:
			moon_sums[k] = int(moon_sums.get(k, 0)) + int(moon[k])
		var phases: Dictionary = f["phases"]
		for k: String in phases:
			phase_sums[k] = int(phase_sums.get(k, 0)) + int(phases[k])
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
		"moon": moon_sums,
		"phases": phase_sums,
	}


## One seeded fight played by a bot. Returns {won, turns, health_start, health_end, hp_lost, max_turn_damage,
## stuck (the fight was still going when the bot's turn guard stopped it)}.
static func play_one(deck: Array[CardData], encounter: EncounterData, policy: CombatBot.Policy, rng_seed: int, bot_seed: int, health: int, max_health: int, settings: CombatSettings = null,
		passives: WitchPassives = null) -> Dictionary:
	var req := CombatRequest.new()
	req.encounter = encounter
	req.deck = deck
	req.rng_seed = rng_seed
	req.health = health
	req.max_health = max_health
	req.witch_passives = passives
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
		"moon": moonlight_stats(engine),
		"phases": phase_stats(engine, won),
	}


## A two-phase boss fight in turns, from the event log (empty without a STUNNED event): half (1), half_turn (the player
## turn that brought it to its threshold), and once it changed: second (1), second_turns (the player turns after the
## change), partner_killed (1) and partner_turns (the player turns its partner lived) when the partner died before it.
## The same with a "won_" prefix for a won fight only.
static func phase_stats(engine: CombatEngine, won: bool) -> Dictionary:
	var out: Dictionary = {}
	var turn: int = 0
	var changed_at: int = 0
	var owner_down: bool = false
	for event: CombatEvent in engine.event_log:
		match event.type:
			CombatEvent.Type.PLAYER_TURN_STARTED:
				turn += 1
			CombatEvent.Type.STUNNED:
				if not out.has("half"):
					out["half"] = 1
					out["half_turn"] = turn
			CombatEvent.Type.FAMILIAR_SWALLOWED:
				changed_at = turn
				out["second"] = 1
			CombatEvent.Type.ENEMY_DIED:
				# The owner of a phase two falls before the partner it takes along, so a partner first was killed.
				if out.has("second") and not out.has("partner_killed") and not owner_down:
					if event.target.enemy_data.phase_two_partner != null:
						owner_down = true
					else:
						out["partner_killed"] = 1
						out["partner_turns"] = turn - changed_at
	if out.has("second"):
		out["second_turns"] = turn - changed_at
	if won:
		for key: String in out.keys():
			out["won_" + key] = out[key]
	return out


## How the bot used the Moonlight reserve meter (ADRs moonlight-is-a-reserve-meter-..., moonlight-break-frees-the-locked-
## room-and-keeps-the-free-moonlight), from the event log: spenders played lit / unlit, Moon-phase links that fizzled,
## sequence breaks, breaks that freed locked Moonlight, and the free Moonlight the meter held when each spender was
## played (lit_free_sum / unlit_free_sum: the meter before the payment).
static func moonlight_stats(engine: CombatEngine) -> Dictionary:
	var out: Dictionary = {"lit": 0, "unlit": 0, "fizzled": 0, "breaks": 0, "breaks_freeing_locked": 0, "plays": 0, "turns": 0}
	var locked: int = 0
	var broke_pending: bool = false
	var turn_plays: int = -1
	for event: CombatEvent in engine.event_log + [CombatEvent.make(CombatEvent.Type.PLAYER_TURN_STARTED)]:
		match event.type:
			CombatEvent.Type.PLAYER_TURN_STARTED:
				# turns_ge<k>: player turns with at least k cards played (the Card Lab's meter slots).
				if turn_plays >= 0:
					out["turns"] = int(out["turns"]) + 1
					for k: int in range(1, mini(turn_plays, 6) + 1):
						out["turns_ge%d" % k] = int(out.get("turns_ge%d" % k, 0)) + 1
				turn_plays = 0
			CombatEvent.Type.CARD_PLAYED:
				turn_plays += 1
				out["plays"] = int(out["plays"]) + 1
			CombatEvent.Type.GATE_RESOLVED:
				var key: String = "lit" if event.text == "lit" else "unlit"
				out[key] = int(out[key]) + 1
			CombatEvent.Type.MOON_PHASE_FIZZLED:
				out["fizzled"] = int(out["fizzled"]) + 1
			CombatEvent.Type.SEQUENCE_BROKEN:
				out["breaks"] = int(out["breaks"]) + 1
				broke_pending = locked > 0
			CombatEvent.Type.MOONLIGHT_LOCKED:
				if broke_pending and event.amount == 0:
					out["breaks_freeing_locked"] = int(out["breaks_freeing_locked"]) + 1
				broke_pending = false
				locked = event.amount
	return out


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
## Damage enemies take on their own turn (a tempted enemy's attacks) is not counted.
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


## data/cards/<id>.tres or data/cards/tokens/<id>.tres (null with an error when missing).
static func load_card(id: String) -> CardData:
	var path: String = "res://data/cards/%s.tres" % id
	if not ResourceLoader.exists(path):
		path = "res://data/cards/tokens/%s.tres" % id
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


## Deck from a spec: "starter" or a data/decks id, then cards on top: "starter+card_id+card_id..." (data/cards ids).
static func parse_deck(spec: String) -> Array[CardData]:
	var ids: PackedStringArray = spec.split("+")
	var deck: Array[CardData] = []
	if ids[0] == "starter":
		deck = load_starter_deck()
	else:
		var path: String = "res://data/decks/%s.tres" % ids[0]
		if ResourceLoader.exists(path):
			deck = (load(path) as DeckData).cards.duplicate()
		else:
			push_error("CombatSim: no deck %s" % path)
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
	return "%s\n  win_rate=%.1f%% (%d/%d)  avg_hp_lost_when_won=%.1f  avg_turns=%.2f (won: avg %.2f, median %.0f, p25 %.0f, p75 %.0f)\n  turn_hist(won)=%s  max_turn_damage=%d (avg of per-fight max %.1f)  stuck=%d\n  %s\n  %s%s" % [
		label, float(r["win_rate"]) * 100.0, r["wins"], r["fights"], r["avg_hp_lost_won"], r["avg_turns"], r["avg_turns_won"],
		r["median_turns"], r["p25_turns"], r["p75_turns"], str(r["turn_histogram"]), r["max_turn_damage"], r["avg_max_turn_damage"], r["stuck"],
		format_flow(r.get("flow", {})), format_moon(r.get("moon", {})),
		format_phases(r.get("phases", {}))]


## "half health on turn 5.1 (98 fights) ..." from summed [method phase_stats], on a line of its own; "" for a fight without a second phase.
static func format_phases(p: Dictionary) -> String:
	if int(p.get("half", 0)) == 0:
		return ""
	var parts: PackedStringArray = []
	for prefix: String in ["", "won_"]:
		var half: int = int(p.get(prefix + "half", 0))
		var second: int = int(p.get(prefix + "second", 0))
		var killed: int = int(p.get(prefix + "partner_killed", 0))
		parts.append("%s: half health on turn %.1f (%d fights), phase two %.1f turns (%d), partner killed in %d after %.1f turns" % [
				"won" if prefix != "" else "all", float(p.get(prefix + "half_turn", 0)) / maxi(1, half), half,
				float(p.get(prefix + "second_turns", 0)) / maxi(1, second), second, killed,
				float(p.get(prefix + "partner_turns", 0)) / maxi(1, killed)])
	return "\n  phases, " + "\n  phases, ".join(parts)


## "moonlight: spenders lit 12 / unlit 3 (80% lit)  moon-phase fizzled 0  breaks 40 (5 freed locked)" from summed
## [method moonlight_stats] counts.
static func format_moon(moon: Dictionary) -> String:
	if moon.is_empty():
		return ""
	var lit: int = int(moon.get("lit", 0))
	var unlit: int = int(moon.get("unlit", 0))
	var turns: int = maxi(1, int(moon.get("turns", 0)))
	var reach: PackedStringArray = []
	for k: int in range(1, 7):
		reach.append("%d+:%.0f%%" % [k, 100.0 * int(moon.get("turns_ge%d" % k, 0)) / turns])
	return "moonlight: plays %d  spenders lit %d / unlit %d (%.0f%% lit)  moon-phase fizzled %d  breaks %d (%d freed locked Moonlight)\n  plays per turn: %s" % [
		int(moon.get("plays", 0)), lit, unlit, 100.0 * lit / maxi(1, lit + unlit), int(moon.get("fizzled", 0)),
		int(moon.get("breaks", 0)), int(moon.get("breaks_freeing_locked", 0)), " ".join(reach)]


## "dmg/turn 14.2  ally support/turn 3.1 (22%)  self support/turn 1.0" from summed damage_and_support counts.
static func format_flow(flow: Dictionary) -> String:
	if flow.is_empty() or int(flow.get("turns", 0)) == 0:
		return ""
	var t: float = float(flow["turns"])
	var dmg: float = float(flow["player_damage"]) / t
	var ally: float = float(flow["ally_support"]) / t
	return "player dmg/turn %.1f  ally support/turn %.1f (%.0f%% of dmg)  self support/turn %.1f" % [dmg, ally, 100.0 * ally / maxf(1.0, dmg), float(flow["self_support"]) / t]
