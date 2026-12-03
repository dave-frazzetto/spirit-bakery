class_name CombatRunSim
extends RefCounted
## Headless balance simulation of a whole dungeon run (data/dungeon/abyss_map.tscn): three combats with the
## witch's health carried over, a reward card joining the deck after each win (best of a 3-card offer from
## the real RewardGenerator), and optionally a campfire between the second and the third fight (every
## route of the map has exactly one campfire there). No cauldron, altar or shop is simulated.

const CAMPFIRE_FRACTION: float = 1.0 / 3.0
const COMBATS: int = 3


## Plays [param runs] runs (seeds base_seed+1..). [param campfire_every]: 2 = campfire on every second run
## (half the runs), 1 = always, 0 = never. Returns {runs, win_rate, reached (array: runs that started fight 1,
## 2, 3), final_health_avg (won runs)}.
static func run(policy: CombatBot.Policy, runs: int, campfire_every: int = 2, settings: CombatSettings = null, base_seed: int = 0, encounter: EncounterData = null) -> Dictionary:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
	var enc: EncounterData = encounter if encounter != null else load("res://data/encounters/abyss_trio.tres") as EncounterData
	var max_health: int = (load("res://data/new_game.tres") as NewGameConfig).max_health
	var wins: int = 0
	var reached: Array[int] = [0, 0, 0]
	var health_sum: int = 0
	for i: int in runs:
		var run_seed: int = base_seed + i + 1
		var rng := RandomNumberGenerator.new()
		rng.seed = run_seed * 104729
		var deck: Array[CardData] = CombatSim.load_starter_deck()
		var health: int = max_health
		var campfire: bool = campfire_every > 0 and i % campfire_every == 0
		var alive: bool = true
		for fight: int in COMBATS:
			reached[fight] += 1
			if fight == 2 and campfire:
				health = mini(max_health, health + int(floor(max_health * CAMPFIRE_FRACTION + 0.0001)))
			var req := CombatRequest.new()
			req.encounter = enc
			req.deck = deck
			req.health = health
			req.max_health = max_health
			req.rng_seed = run_seed * 31 + fight
			var engine: CombatEngine = CombatEngine.from_request(req, settings)
			var bot := CombatBot.new(policy, run_seed * 7919 + fight)
			bot.play_fight(engine)
			if engine.outcome != CombatEngine.Outcome.WON or engine.witch.health <= 0:
				alive = false
				break
			health = engine.witch.health
			var offer: Array[CardData] = RewardGenerator.new(pool).generate(rng)
			var pick: CardData = best_of(offer)
			if pick != null:
				deck.append(pick)
		if alive:
			wins += 1
			health_sum += health
	return {"runs": runs, "win_rate": float(wins) / runs, "reached": reached, "final_health_avg": float(health_sum) / maxi(1, wins)}


## Default dream-run path: n1 guard -> n2 guard -> campfire -> n4b guard -> shop (skipped) -> boss. (On the real
## map n2_combat leads to n3a_campfire / n4a_cauldron; this path takes n2's fight and n4b's fight both, the hardest
## combat ramp, with one campfire. Pass another node list to [method dream_run] for a real map route.)
const DREAM_PATH: PackedStringArray = ["n1_combat", "n2_combat", "n3b_campfire", "n4b_combat", "n5_shop", "n6_final"]


## Whole runs on the real map data (data/dungeon/abyss_map.tscn through [method DungeonLayout.build]) along
## [param path] (map node ids). Combat nodes: with probability [param optional_chance] one optional fight first
## (a random entry of the node's optional_encounters, NORMAL reward tier), then the guard (a random entry of
## guard_encounters, or [param guard_index] when >= 0; index 0 on the final node = the boss; GUARD tier). Depth =
## the node's map level. Campfire nodes heal by the campfire scene's heal_fraction; cauldron, altar and shop are
## skipped. Health carries over; a reward card joins the deck after every won fight, chosen by [param pick]:
## "focus:<school>" (best-ranked card of that school in the offer, else best-ranked), "best" or "first".
## Returns raw sums so parallel processes can be merged (see [method format_dream]).
static func dream_run(policy: CombatBot.Policy, runs: int, pick: String = "best", optional_chance: float = 0.0, base_seed: int = 0, path: PackedStringArray = DREAM_PATH, guard_index: int = -1, settings: CombatSettings = null) -> Dictionary:
	var map: DungeonMapData = DungeonLayout.build(load("res://data/dungeon/abyss_map.tscn") as PackedScene)
	var pool: RewardPool = map.reward_pool if map.reward_pool != null else load("res://data/dungeon/reward_pool.tres") as RewardPool
	var max_health: int = (load("res://data/new_game.tres") as NewGameConfig).max_health
	var heal_fraction: float = campfire_heal_fraction()
	var wins: int = 0
	var final_health_sum: int = 0
	var reached: Dictionary = {}
	var died_at: Dictionary = {}
	var stages: Dictionary = {}
	var stage_order: PackedStringArray = []
	var card_runs: Dictionary = {}
	var school_cards_total: Dictionary = {"none": 0, "lullaby": 0, "sleepwalk": 0, "lucid": 0}
	var decks_shown: PackedStringArray = []
	var stuck: int = 0
	for i: int in runs:
		var run_seed: int = base_seed + i + 1
		var rng := RandomNumberGenerator.new()
		rng.seed = run_seed * 104729
		var deck: Array[CardData] = CombatSim.load_starter_deck()
		var health: int = max_health
		var alive: bool = true
		var fight_index: int = 0
		for node_id: String in path:
			var node: MapNodeData = map.get_node_data(StringName(node_id))
			if node == null:
				push_error("dream_run: no map node %s" % node_id)
				continue
			reached[node_id] = int(reached.get(node_id, 0)) + 1
			if node.kind == MapNodeData.Kind.CAMPFIRE:
				health = mini(max_health, health + RunState.heal_amount_for(max_health, heal_fraction))
				continue
			if not node.is_combat():
				continue
			var fights: Array[Dictionary] = []
			var optionals: Array[EncounterData] = _non_null(node.optional_encounters)
			if not node.is_final and not optionals.is_empty() and rng.randf() < optional_chance:
				fights.append({"enc": optionals[rng.randi_range(0, optionals.size() - 1)], "role": "optional", "tier": RewardGenerator.Tier.NORMAL})
			# Guards are per exit door: only slots below the number of exits ever spawn in a room.
			var guards: Array[EncounterData] = _non_null(node.guard_encounters)
			if not node.is_final and node.next.size() > 0 and guards.size() > node.next.size():
				guards = guards.slice(0, node.next.size())
			if not guards.is_empty():
				var g: int = 0 if node.is_final else (guard_index if guard_index >= 0 else rng.randi_range(0, guards.size() - 1))
				fights.append({"enc": guards[mini(g, guards.size() - 1)], "role": "guard", "tier": RewardGenerator.Tier.GUARD})
			for fight: Dictionary in fights:
				var enc: EncounterData = fight["enc"]
				var label: String = "%s/%s" % [node_id, fight["role"]]
				if not stages.has(label):
					stages[label] = {"fights": 0, "wins": 0, "hp_lost": 0, "turns": 0, "max_turn_damage": 0, "turn_damage_sum": 0, "encounters": {}}
					stage_order.append(label)
				fight_index += 1
				var f: Dictionary = CombatSim.play_one(deck, enc, policy, run_seed * 31 + fight_index, run_seed * 7919 + fight_index, health, max_health, settings)
				var st: Dictionary = stages[label]
				st["fights"] = int(st["fights"]) + 1
				st["max_turn_damage"] = maxi(int(st["max_turn_damage"]), int(f["max_turn_damage"]))
				st["turn_damage_sum"] = int(st["turn_damage_sum"]) + int(f["max_turn_damage"])
				var enc_id: String = enc.resource_path.get_file().get_basename()
				var per_enc: Dictionary = st["encounters"]
				var ew: Array = per_enc.get(enc_id, [0, 0, 0])
				ew[0] += 1
				if f["stuck"]:
					stuck += 1
				if not f["won"]:
					per_enc[enc_id] = ew
					alive = false
					break
				ew[1] += 1
				ew[2] += int(f["hp_lost"])
				per_enc[enc_id] = ew
				st["wins"] = int(st["wins"]) + 1
				st["hp_lost"] = int(st["hp_lost"]) + int(f["hp_lost"])
				st["turns"] = int(st["turns"]) + int(f["turns"])
				health = int(f["health_end"])
				var offer: Array[CardData] = RewardGenerator.new(pool, deck).generate_offer(fight["tier"], node.level, rng)
				var chosen: CardData = pick_from(offer, pick)
				if chosen != null:
					deck.append(chosen)
			if not alive:
				died_at[node_id] = int(died_at.get(node_id, 0)) + 1
				break
		if alive:
			wins += 1
			final_health_sum += health
		var seen: Dictionary = {}
		for card: CardData in deck:
			school_cards_total[_school_name(card.school)] = int(school_cards_total[_school_name(card.school)]) + 1
			if card.school != CardData.School.NONE and not seen.has(card.display_name):
				seen[card.display_name] = true
				var cr: Array = card_runs.get(card.display_name, [0, 0])
				cr[0] += 1
				if alive:
					cr[1] += 1
				card_runs[card.display_name] = cr
		if decks_shown.size() < 3:
			decks_shown.append(("WON " if alive else "LOST ") + CombatSim.deck_summary(deck))
	return {
		"runs": runs, "wins": wins, "win_rate": float(wins) / maxi(1, runs), "final_health_sum": final_health_sum,
		"path": Array(path), "reached": reached, "died_at": died_at, "stages": stages, "stage_order": Array(stage_order),
		"card_runs": card_runs, "school_cards": school_cards_total, "sample_decks": Array(decks_shown), "stuck": stuck, "campfire_heal": RunState.heal_amount_for(max_health, heal_fraction),
	}


## The campfire perk's heal share: heal_fraction from campfire.tscn when it overrides it, else the default in
## campfire.gd. Read as text: the script needs autoloads (DialogueManager) that a -s sim script does not have.
static func campfire_heal_fraction() -> float:
	var regex := RegEx.create_from_string("heal_fraction\\s*(?::\\s*float)?\\s*=\\s*([0-9.]+)(?:\\s*/\\s*([0-9.]+))?")
	for path: String in ["res://features/dungeon/perks/campfire.tscn", "res://features/dungeon/perks/campfire.gd"]:
		var text: String = FileAccess.get_file_as_string(path)
		var m: RegExMatch = regex.search(text)
		if m != null:
			var value: float = float(m.get_string(1))
			if m.get_string(2) != "":
				value /= float(m.get_string(2))
			return value
	return CAMPFIRE_FRACTION


## Reward pick policy: "focus:<school>", "best" or "first".
static func pick_from(offer: Array[CardData], pick: String) -> CardData:
	if offer.is_empty():
		return null
	if pick == "first":
		return offer[0]
	if pick.begins_with("focus:"):
		var school: CardData.School = CombatSim.school_of(pick.substr(6))
		var focused: Array[CardData] = []
		for card: CardData in offer:
			if card.school == school:
				focused.append(card)
		if not focused.is_empty():
			return best_of(focused)
	return best_of(offer)


static func _non_null(list: Array[EncounterData]) -> Array[EncounterData]:
	var out: Array[EncounterData] = []
	for e: EncounterData in list:
		if e != null:
			out.append(e)
	return out


static func _school_name(school: CardData.School) -> String:
	return ["none", "lullaby", "sleepwalk", "lucid"][school]


## Human-readable dream-run report (works on one process's result or on merged sums).
static func format_dream(label: String, r: Dictionary) -> String:
	var runs: int = int(r["runs"])
	var lines: PackedStringArray = []
	lines.append("%s: runs=%d win_rate=%.1f%% (%d) avg_final_health_won=%.1f stuck=%d" % [label, runs, 100.0 * int(r["wins"]) / maxi(1, runs), int(r["wins"]), float(r["final_health_sum"]) / maxi(1, int(r["wins"])), int(r["stuck"])])
	var reached_parts: PackedStringArray = []
	for node_id: String in r["path"]:
		reached_parts.append("%s=%d(died %d)" % [node_id, int(r["reached"].get(node_id, 0)), int(r["died_at"].get(node_id, 0))])
	lines.append("  reached: " + " ".join(reached_parts) + "  (campfire heals %d)" % int(r.get("campfire_heal", 0)))
	for label2: String in r["stage_order"]:
		var st: Dictionary = r["stages"][label2]
		var w: int = maxi(1, int(st["wins"]))
		var enc_parts: PackedStringArray = []
		for enc_id: String in st["encounters"]:
			var ew: Array = st["encounters"][enc_id]
			enc_parts.append("%s %d/%d lost%.1f" % [enc_id, int(ew[1]), int(ew[0]), float(ew[2]) / maxi(1, int(ew[1]))])
		lines.append("  %-22s fights=%d won=%d avg_hp_lost=%.1f avg_turns=%.2f max_turn_dmg=%d (avg %.1f)  [%s]" % [label2, int(st["fights"]), int(st["wins"]), float(st["hp_lost"]) / w, float(st["turns"]) / w, int(st["max_turn_damage"]), float(st["turn_damage_sum"]) / maxi(1, int(st["fights"])), ", ".join(enc_parts)])
	var sc: Dictionary = r["school_cards"]
	lines.append("  final deck avg cards per run: none %.1f, lullaby %.1f, sleepwalk %.1f, lucid %.1f" % [float(sc["none"]) / maxi(1, runs), float(sc["lullaby"]) / maxi(1, runs), float(sc["sleepwalk"]) / maxi(1, runs), float(sc["lucid"]) / maxi(1, runs)])
	var card_parts: PackedStringArray = []
	var names: Array = r["card_runs"].keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(r["card_runs"][a][0]) > int(r["card_runs"][b][0]))
	for card_name: String in names:
		var cr: Array = r["card_runs"][card_name]
		card_parts.append("%s %d runs win %.0f%%" % [card_name, int(cr[0]), 100.0 * int(cr[1]) / maxi(1, int(cr[0]))])
	lines.append("  picked (runs that ended with it, win rate of those): " + "; ".join(card_parts))
	for d: String in r.get("sample_decks", []):
		lines.append("  deck: " + d)
	return "\n".join(lines)


## Reward ranking of a good player for the dream deck, keyed by display name; a good player takes the best of the
## offer, and focus:<school> picks take the best of that school. Measured (chain-aim slice, STRONG bot) with
## `run_combat_sim.gd -- cards strong 16 <pool index> enc=warden_host,spore_shell,brood_queen`: starter + 2 copies
## of the card, score = average witch health left at the end of those fights (a loss counts 0); rank =
## 70 + 3 x (score - the starter's score 31.1), so 70 = no better than the starter alone. One card at a time:
## synergy cards (Echo, Lull, Nightcap, Deep Slumber) rank low alone. Re-measure after a balance pass.
const REWARD_RANK: Dictionary[String, int] = {
	"Lead Astray": 96, # +8.6 health left over the starter
	"Beckon": 95, # +8.2
	"Mass Somnambulism": 94, # +7.9
	"Daydream": 92, # +7.4
	"Drowsy": 89, # +6.2
	"Déjà Vu": 88, # +6.0
	"Lucid Ward": 86, # +5.4
	"Dream Within a Dream": 78, # +2.8
	"Sweet Nothings": 77, # +2.3
	"Rude Awakening": 76, # +2.0
	"Turned Against": 75, # +2.0
	"Sleepwalker's Guard": 74, # +1.3
	"Marionette Dance": 71, # +0.1
	"Dreamless": 70, # -0.1
	"Lucid Strike": 70, # -0.1
	"Pillow Jab": 69, # -0.3
	"Puppet Strings": 69, # -0.3
	"Hush Ward": 69, # -0.4
	"Counting Sheep": 68, # -0.5
	"Lull": 67, # -0.9
	"Waking Thought": 67, # -1.1
	"Deep Slumber": 66, # -1.3
	"Nightcap": 65, # -1.7
	"Echo": 57, # -4.4
}


## The offered card with the best [constant REWARD_RANK].
static func best_of(offer: Array[CardData]) -> CardData:
	var best: CardData = null
	var best_value: int = -1
	for card: CardData in offer:
		var value: int = REWARD_RANK.get(card.display_name, 0)
		if value > best_value:
			best_value = value
			best = card
	return best


static func format(label: String, r: Dictionary) -> String:
	return "%s: runs=%d run_win_rate=%.1f%% reached_fight=%s avg_final_health=%.1f" % [label, r["runs"], float(r["win_rate"]) * 100.0, str(r["reached"]), r["final_health_avg"]]
