class_name CombatBot
extends RefCounted
## Automatic players for the engine, used by the balance simulation and automated playthrough tests.
##
## - GREEDY: each step enumerates sacrifice+play plans for the current hand (cards of the same kind are
##   interchangeable), simulates each on a copy of the fight through the end of the enemy turn and picks
##   the best score (kills, enemy health, own health). It cannot peek at the draw order. A plan may aim its first
##   play at another enemy (the aim persists, so the whole plan hits it).
## - RANDOM: uniformly random legal actions (a weak, careless player).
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


## Plays the whole fight; returns the number of player turns used. [param max_turns] guards runaways.
func play_fight(engine: CombatEngine, max_turns: int = 40) -> int:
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
		var pick: CombatAction = actions[rng.randi_range(0, actions.size() - 1)]
		match pick.type:
			CombatAction.Type.PLAY:
				engine.play_card(pick.hand_index, pick.target)
			CombatAction.Type.SACRIFICE:
				engine.sacrifice_card(pick.hand_index)
			_:
				engine.end_turn()
				return
	if same_turn(engine, turn):
		engine.end_turn()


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
			if index < 0:
				break
			if int(step["type"]) == CombatAction.Type.PLAY:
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
## [param target] (index in engine.enemies, -1 = keep) aims the first play; later plays keep that aim.
func _execute(engine: CombatEngine, sacs: Array[CardData], plays: Array[CardData], target: int = -1) -> void:
	var turn: int = engine.turn
	for card: CardData in sacs:
		if not same_turn(engine, turn):
			return
		engine.sacrifice_card(engine.hand.find(card))
	for card: CardData in plays:
		if not same_turn(engine, turn):
			return
		var index: int = engine.hand.find(card)
		if index >= 0:
			var aim_at: Combatant = engine.enemies[target] if target >= 0 and target < engine.enemies.size() else null
			engine.play_card(index, aim_at)
			target = -1


func _best_plan(engine: CombatEngine) -> Dictionary:
	var groups: Array[Dictionary] = []
	for card: CardData in engine.hand:
		var found: bool = false
		for g: Dictionary in groups:
			if g["card"] == card:
				g["count"] = int(g["count"]) + 1
				found = true
				break
		if not found:
			groups.append({"card": card, "count": 1})
	var best_score: float = -INF
	var best: Dictionary = {"sacs": [] as Array[CardData], "plays": [] as Array[CardData], "target": -1}
	var plans: Array[Dictionary] = []
	_enumerate(groups, 0, [], [], plans)
	for plan: Dictionary in plans:
		var sacs: Array[CardData] = plan["sacs"]
		var plays: Array[CardData] = plan["plays"]
		var gained: int = engine.settings.sacrifice_mana * sacs.size()
		var cost: int = 0
		for c: CardData in plays:
			cost += c.cost
		if engine.mana + gained < cost:
			continue
		var targets: Array[int] = [-1]
		# The first play carries the aim; it matters when any planned card hits the aimed enemy, or when the first
		# play re-aims the replay of attacks already in the sequence (engine.aim_matters).
		if not plays.is_empty() and (engine.aim_matters(plays[0]) or (engine.enemies.size() > 1 \
				and plays.any(func(c: CardData) -> bool: return c.hits_aimed_enemy()))):
			var current: Combatant = engine.aimed_enemy()
			for t: int in engine.enemies.size():
				if engine.enemies[t] != current:
					targets.append(t)
		for t: int in targets:
			var score: float = _evaluate(engine, sacs, plays, t)
			if score > best_score:
				best_score = score
				best = plan.duplicate()
				best["target"] = t
	return best


## Each card kind: play it (0 or 1 copy) and/or sacrifice some copies. Plays must have distinct costs.
func _enumerate(groups: Array[Dictionary], index: int, sacs: Array[CardData], plays: Array[CardData], out: Array[Dictionary]) -> void:
	if index >= groups.size():
		var sorted_plays: Array[CardData] = plays.duplicate()
		sorted_plays.sort_custom(func(a: CardData, b: CardData) -> bool: return a.cost < b.cost)
		for i: int in range(1, sorted_plays.size()):
			if sorted_plays[i].cost == sorted_plays[i - 1].cost:
				return
		out.append({"sacs": sacs.duplicate(), "plays": sorted_plays})
		return
	var card: CardData = groups[index]["card"]
	var count: int = groups[index]["count"]
	for play: int in range(0, mini(1, count) + 1):
		for sac: int in range(0, count - play + 1):
			var next_sacs: Array[CardData] = sacs.duplicate()
			for i: int in sac:
				next_sacs.append(card)
			var next_plays: Array[CardData] = plays.duplicate()
			for i: int in play:
				next_plays.append(card)
			_enumerate(groups, index + 1, next_sacs, next_plays, out)


func _evaluate(engine: CombatEngine, sacs: Array[CardData], plays: Array[CardData], target: int = -1) -> float:
	var sim: CombatEngine = engine.clone(true)
	_execute(sim, sacs, plays, target)
	if same_turn(sim, engine.turn):
		sim.end_turn()
	if sim.outcome == CombatEngine.Outcome.WON:
		return 10000.0 + sim.witch.health - sim.turn
	if sim.outcome == CombatEngine.Outcome.LOST:
		return -10000.0
	var score: float = weight_witch_health * sim.witch.health + weight_witch_block * sim.witch.block
	for foe: Combatant in sim.enemies:
		score -= weight_enemy_health * foe.health + weight_enemy_block * foe.block
	score += 25.0 * sim.fallen.size()
	# Tie-break: with a full mana pool every turn, a hand of cards that change nothing the score sees (draws,
	# block against an enemy that never attacks) would otherwise sit in hand forever. Playing cycles the hand.
	score += 0.01 * plays.size()
	return score
