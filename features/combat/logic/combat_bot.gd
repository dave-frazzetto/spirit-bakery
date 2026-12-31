class_name CombatBot
extends RefCounted
## Automatic players for the engine, used by the balance simulation and automated playthrough tests.
##
## - GREEDY: each step enumerates sacrifice+play plans for the current hand (every ordered choice of cards to play,
##   copies of a card interchangeable, plus the sacrifices to make first), simulates each on a copy of the fight through the end of the enemy turn and picks
##   the best score (kills, enemy health, own health). It cannot peek at the draw order. A plan may aim its first
##   play at another enemy (the aim persists, so the whole plan hits it).
## - RANDOM: uniformly random legal actions (a weak, careless player), but it only pays health when that makes a card
##   affordable.
## - STRONG: searches whole-turn action sequences on clones with [CombatPlanner] (plays fair: unknown
##   draw order, sees intents). Replans whenever a draw changed its hand.

enum Policy { GREEDY, RANDOM, STRONG }

var policy: Policy = Policy.GREEDY
var rng := RandomNumberGenerator.new()
var planner := CombatPlanner.new()
## Weights of the greedy evaluation (designer-tunable for the sim, not for the game).
var weight_enemy_health: float = 1.0
var weight_enemy_block: float = 0.3
var weight_witch_health: float = 1.3
var weight_witch_block: float = 0.0
## Score of one enemy shield charge (it eats a whole hit; placeholder for slice 4).
var weight_enemy_shield: float = 4.0
## Score of one point of Haunt damage still to come, as a share of a point taken now.
var weight_pending_haunt: float = 0.7


func _init(bot_policy: Policy = Policy.GREEDY, rng_seed: int = 1) -> void:
	policy = bot_policy
	rng.seed = rng_seed


## Plays one full player turn (ends with end_turn unless the fight ended first or the turn ended by itself,
## see [member CombatSettings.auto_end_turn]).
func play_turn(engine: CombatEngine) -> void:
	if policy == Policy.RANDOM:
		_random_turn(engine)
	elif policy == Policy.STRONG:
		_strong_turn(engine)
	else:
		_greedy_turn(engine)


## Player turns after which a fight counts as a runaway (a two-phase boss takes a weak deck far more than 40).
const MAX_TURNS: int = 120


## Plays the whole fight; returns the number of player turns used. [param max_turns] guards runaways.
func play_fight(engine: CombatEngine, max_turns: int = MAX_TURNS) -> int:
	while not engine.is_over() and engine.turn <= max_turns:
		play_turn(engine)
	return engine.turn


## The next batch the greedy policy would do right now: {"sacs": Array[CardData], "plays": Array[CardData],
## "target": int} (target = index in engine.enemies the first play aims at, -1 = keep the aim).
## Both empty means it would end the turn. Lets tests carry the plan out through the combat scene.
func next_plan(engine: CombatEngine) -> Dictionary:
	return _best_plan(engine)


## True while the player turn [param turn] is still the current one (an auto-ended turn moved on).
static func same_turn(engine: CombatEngine, turn: int) -> bool:
	return not engine.is_over() and engine.turn == turn and engine.phase == CombatEngine.Phase.PLAYER_TURN


func _random_turn(engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var guard: int = 0
	while same_turn(engine, turn) and guard < 60:
		guard += 1
		var actions: Array[CombatAction] = engine.legal_actions()
		if not engine.health_sacrifice_useful():
			actions = actions.filter(func(a: CombatAction) -> bool: return a.type != CombatAction.Type.SACRIFICE_HEALTH)
		var pick: CombatAction = actions[rng.randi_range(0, actions.size() - 1)]
		match pick.type:
			CombatAction.Type.PLAY:
				engine.play_card(pick.hand_index, pick.target)
			CombatAction.Type.SACRIFICE:
				engine.sacrifice_card(pick.hand_index)
			CombatAction.Type.SACRIFICE_HEALTH:
				_buy_and_play(engine)
			_:
				engine.end_turn()
				return
	if same_turn(engine, turn):
		engine.end_turn()


## Pays health for a random card it can buy that way and plays it in one go, so no health is paid for nothing.
func _buy_and_play(engine: CombatEngine) -> void:
	var reach: int = engine.mana + engine.health_mana_available()
	var wanted: Array[CardData] = engine.hand.filter(func(c: CardData) -> bool:
		return engine.live_cost(c) > engine.mana and engine.live_cost(c) <= reach)
	var card: CardData = wanted[rng.randi_range(0, wanted.size() - 1)]
	while engine.live_cost(card) > engine.mana:
		if not engine.sacrifice_health():
			return
	engine.play_card(engine.hand.find(card))


func _strong_turn(engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var replans: int = 0
	while same_turn(engine, turn) and replans < 12:
		replans += 1
		var plan: Array[Dictionary] = planner.plan(engine, rng)
		if plan.is_empty():
			break
		for step: Dictionary in plan:
			var card: CardData = step["card"]
			var index: int = engine.hand.find(card)
			if int(step["type"]) == CombatAction.Type.SACRIFICE_HEALTH:
				if not engine.sacrifice_health():
					break
			elif index < 0:
				break
			elif int(step["type"]) == CombatAction.Type.PLAY:
				if not engine.play_card(index, CombatPlanner.target_of(engine, step)):
					break
			else:
				engine.sacrifice_card(index)
			if not same_turn(engine, turn) or CombatPlanner.hand_signature(engine) != step["hand_after"]:
				break
		if not same_turn(engine, turn):
			return
		# Plan finished as predicted (no draw surprised us): nothing more worth doing this turn.
		if CombatPlanner.hand_signature(engine) == plan[plan.size() - 1]["hand_after"]:
			break
	if same_turn(engine, turn):
		engine.end_turn()


func _greedy_turn(engine: CombatEngine) -> void:
	var turn: int = engine.turn
	var guard: int = 0
	while same_turn(engine, turn) and guard < 12:
		guard += 1
		var plan: Dictionary = _best_plan(engine)
		var sacs: Array[CardData] = plan["sacs"]
		var plays: Array[CardData] = plan["plays"]
		if sacs.is_empty() and plays.is_empty():
			break
		_execute(engine, sacs, plays, int(plan.get("target", -1)))
	if same_turn(engine, turn):
		engine.end_turn()


## Carries a plan out; stops when the fight or the turn ends (an auto-ended turn must not spill into the next).
## [param target] (index in engine.enemies, -1 = keep) aims the first play; later plays keep that aim. Returns false
## when a step was refused (a card missing or a play the engine rejected, for example one it cannot pay).
func _execute(engine: CombatEngine, sacs: Array[CardData], plays: Array[CardData], target: int = -1) -> bool:
	var turn: int = engine.turn
	for card: CardData in sacs:
		if not same_turn(engine, turn):
			return true
		if not engine.sacrifice_card(engine.hand.find(card)):
			return false
	for card: CardData in plays:
		if not same_turn(engine, turn):
			return true
		var index: int = engine.hand.find(card)
		if index < 0:
			return false
		# Health buys the missing mana, only when it is enough for this card.
		var cost: int = engine.live_cost(card)
		if cost > engine.mana and cost <= engine.mana + engine.health_mana_available():
			while same_turn(engine, turn) and engine.live_cost(card) > engine.mana and engine.sacrifice_health():
				pass
			if not same_turn(engine, turn):
				return true
			index = engine.hand.find(card)
		var aim_at: Combatant = engine.enemies[target] if target >= 0 and target < engine.enemies.size() else null
		if not engine.play_card(index, aim_at):
			return false
		target = -1
	return true


## Most plans the greedy bot simulates per step (a big hand after draws is cut down to this many).
const MAX_PLANS: int = 400
## Most cards one greedy plan plays (the hand is 4; draws can make it bigger).
const MAX_PLAYS: int = 4


func _best_plan(engine: CombatEngine) -> Dictionary:
	var best_score: float = -INF
	var best: Dictionary = {"sacs": [] as Array[CardData], "plays": [] as Array[CardData], "target": -1}
	var plans: Array[Dictionary] = _enumerate(engine.hand, engine.sacrifice_unlocked())
	for plan: Dictionary in plans:
		var plays: Array[CardData] = plan["plays"]
		var targets: Array[int] = [-1]
		# The first play carries the aim, and only a card that hits a single enemy can aim (engine.aim_matters,
		# the same rule as the scene's aim arrow).
		if not plays.is_empty() and engine.aim_matters(plays[0]):
			var current: Combatant = engine.aimed_enemy()
			for t: int in engine.enemies.size():
				if engine.enemies[t] != current:
					targets.append(t)
		for t: int in targets:
			var score: float = _evaluate(engine, plan["sacs"], plays, t)
			if score > best_score:
				best_score = score
				best = plan.duplicate()
				best["target"] = t
	return best


## Every plan for [param hand]: an ORDERED list of distinct hand cards to play (any costs, any order: live costs,
## Moon-phase, discounts and dynamic costs decide what works, so the simulation judges them), with each choice of
## the remaining cards to sacrifice first (only when [param can_sacrifice]). Copies of one card are interchangeable.
## Sacrificing without playing is never planned. The empty plan (end the turn) comes first.
static func _enumerate(hand: Array[CardData], can_sacrifice: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sequences: Array[Array] = []
	_play_orders(hand.duplicate(), [], sequences)
	for plays: Array in sequences:
		var played: Array[CardData] = []
		played.assign(plays)
		var rest: Array[CardData] = hand.duplicate()
		for card: CardData in played:
			rest.erase(card)
		var sac_options: Array[Array] = [[]]
		if can_sacrifice and not played.is_empty():
			sac_options = _sub_multisets(rest, MAX_PLANS - out.size())
		for sac_list: Array in sac_options:
			if out.size() >= MAX_PLANS:
				return out
			var sacs: Array[CardData] = []
			sacs.assign(sac_list)
			out.append({"sacs": sacs, "plays": played})
	return out


## Every ordered selection (up to [constant MAX_PLAYS] cards) of [param left], copies of one card counted once.
static func _play_orders(left: Array[CardData], prefix: Array, out: Array[Array]) -> void:
	out.append(prefix.duplicate())
	if prefix.size() >= MAX_PLAYS or out.size() >= MAX_PLANS:
		return
	var tried: Dictionary[CardData, bool] = {}
	for i: int in left.size():
		var card: CardData = left[i]
		if tried.has(card):
			continue
		tried[card] = true
		var rest: Array[CardData] = left.duplicate()
		rest.remove_at(i)
		var next: Array = prefix.duplicate()
		next.append(card)
		_play_orders(rest, next, out)


## Every sub-multiset of [param cards] (copies of one card are interchangeable), the empty one first, at most
## [param limit] of them: a hand swollen by draws (Recharge replayed by every play) would otherwise list 2^n.
static func _sub_multisets(cards: Array[CardData], limit: int = MAX_PLANS) -> Array[Array]:
	var groups: Array[CardData] = []
	var counts: Array[int] = []
	for card: CardData in cards:
		var at: int = groups.find(card)
		if at < 0:
			groups.append(card)
			counts.append(1)
		else:
			counts[at] += 1
	var out: Array[Array] = [[]]
	for g: int in groups.size():
		var grown: Array[Array] = []
		for base: Array in out:
			for n: int in range(0, counts[g] + 1):
				if grown.size() >= limit:
					break
				var next: Array = base.duplicate()
				for k: int in n:
					next.append(groups[g])
				grown.append(next)
		out = grown
	return out


func _evaluate(engine: CombatEngine, sacs: Array[CardData], plays: Array[CardData], target: int = -1) -> float:
	var sim: CombatEngine = engine.clone(true)
	if not _execute(sim, sacs, plays, target):
		return -INF
	if same_turn(sim, engine.turn):
		sim.end_turn()
	if sim.outcome == CombatEngine.Outcome.WON:
		return 10000.0 + sim.witch.health - sim.turn
	if sim.outcome == CombatEngine.Outcome.LOST:
		return -10000.0
	var score: float = weight_witch_health * sim.witch.health + weight_witch_block * sim.witch.block
	for foe: Combatant in sim.enemies:
		score -= weight_enemy_health * (foe.health + foe.pending_health()) + weight_enemy_block * foe.block \
				+ weight_enemy_shield * weight_enemy_health * foe.shield_charges
		score += weight_pending_haunt * weight_enemy_health * HauntStatus.pending_on(foe)
	score += 25.0 * sim.fallen.size()
	# Tie-break: with a full mana pool every turn, a hand of cards that change nothing the score sees (draws,
	# block against an enemy that never attacks) would otherwise sit in hand forever. Playing cycles the hand.
	score += 0.01 * plays.size()
	return score
