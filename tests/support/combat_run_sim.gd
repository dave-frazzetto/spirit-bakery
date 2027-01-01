class_name CombatRunSim
extends RefCounted
## Headless balance simulation of a short dungeon run (the old three-fight run, no map): three combats with the
## witch's health carried over, a reward card joining the deck after each win (best of a 3-card offer from
## the real RewardGenerator; a pick policy, default the rarest card offered), and optionally a campfire between the second and the third fight (every
## route of the map has exactly one campfire there). No cauldron, altar or shop is simulated.

const CAMPFIRE_FRACTION: float = 1.0 / 3.0
const COMBATS: int = 3

## The data/cards ids the "wanted" pick takes, best first.
static var wanted_cards: PackedStringArray = []


## Plays [param runs] runs (seeds base_seed+1..). [param campfire_every]: 2 = campfire on every second run
## (half the runs), 1 = always, 0 = never. Returns {runs, win_rate, reached (array: runs that started fight 1,
## 2, 3), final_health_avg (won runs)}.
static func run(policy: CombatBot.Policy, runs: int, campfire_every: int = 2, settings: CombatSettings = null, base_seed: int = 0, encounter: EncounterData = null) -> Dictionary:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
	var enc: EncounterData = encounter if encounter != null else load("res://data/encounters/mite_pair.tres") as EncounterData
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
		var pity := RarityPity.new()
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
			var offer: Array[CardData] = RewardGenerator.new(pool).generate_offer(fight + 1, rng, -1, [], pity)
			pity.record(offer)
			var pick: CardData = pick_from(offer, "rarest", rng)
			if pick != null:
				deck.append(pick)
		if alive:
			wins += 1
			health_sum += health
	return {"runs": runs, "win_rate": float(wins) / runs, "reached": reached, "final_health_avg": float(health_sum) / maxi(1, wins)}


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


## Reward pick policy: "rarest" (the highest rarity in the offer, ties broken with [param rng]), "random" (any
## offered card, with [param rng]), "first" (the first card offered) or "wanted" (the offered card that stands first in
## [member wanted_cards], a player building toward a deck; else the rarest).
static func pick_from(offer: Array[CardData], pick: String, rng: RandomNumberGenerator) -> CardData:
	if offer.is_empty():
		return null
	match pick:
		"first":
			return offer[0]
		"random":
			return offer[rng.randi_range(0, offer.size() - 1)]
		"wanted":
			for id: String in wanted_cards:
				for card: CardData in offer:
					if card != null and card.resource_path.get_file().get_basename() == id:
						return card
	var top: int = -1
	for card: CardData in offer:
		top = maxi(top, int(card.rarity))
	var best: Array[CardData] = []
	for card: CardData in offer:
		if int(card.rarity) == top:
			best.append(card)
	return best[rng.randi_range(0, best.size() - 1)]


static func format(label: String, r: Dictionary) -> String:
	return "%s: runs=%d run_win_rate=%.1f%% reached_fight=%s avg_final_health=%.1f" % [label, r["runs"], float(r["win_rate"]) * 100.0, str(r["reached"]), r["final_health_avg"]]
