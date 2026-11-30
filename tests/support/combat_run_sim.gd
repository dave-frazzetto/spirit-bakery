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


## Reward ranking of a good player: the win rate of the starter deck plus that card against the Abyss Trio at
## 24 health (a typical mid-run health), measured with the STRONG bot over 60 fights per card (`-- cards strong 60 <pool index>`). A good player takes the best of the offer. Re-measure after big
## balance changes with `run_combat_sim.gd -- cards`.
const REWARD_RANK: Dictionary[String, int] = {
	"Dream Sugar Storm": 100,
	"Obi's Lullaby": 95,
	"Abyssal Eclair": 95,
	"Cinnamon Kick": 93,
	"Sticky Sweep": 92,
	"Spirit Whisk": 88,
	"Grandmother's Recipe": 88,
	"Iced Bulwark": 87,
	"Feast of Sweets": 83,
	"Heart Tart": 75,
	"Caramel Snare": 70,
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
