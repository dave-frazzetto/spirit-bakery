class_name CombatPlanner
extends RefCounted
## Search-based player for the balance simulation (the STRONG bot). For the current player turn it
## explores action sequences (play a card, sacrifice a card, end the turn) on clones of the fight, ends
## the turn on each clone so the enemies really act, and scores the resulting state.
##
## It plays fair: the clone's draw pile is re-shuffled (with the planner's own RNG) so the search never sees
## the real draw order, and what it knows about the enemies is what the player sees (their intents).
## Nodes are de-duplicated by a state key and capped, so a turn is decided well under a second.
## Plays may aim (PRD dream-deck "chain aim"): a play is tried keeping the aim and, only when aiming changes
## something ([method CombatEngine.aim_matters]), aimed at each other living enemy.

## Search budget: states expanded per planning call.
var max_nodes: int = 700
## Also search plays aimed at other enemies (off = always keep the aim; for sim comparisons).
var search_aims: bool = true
## Weights of the end-of-turn evaluation (after the enemies acted). Sim-only tuning, not game data.
var w_witch_health: float = 1.0
var w_enemy_health: float = 1.0
## Bonus per dead enemy, scaled by its max health (a dead enemy never acts again).
var w_kill: float = 6.0
## Weight of the damage the enemies' next intents would deal (before the witch can block it).
var w_next_threat: float = 0.4

## Below this health every missing point counts [member w_low_health] extra: a careful player trades damage
## for safety when the witch is low (matters across a dungeon run where health carries over).
var low_health_threshold: int = 20
var w_low_health: float = 1.0
## Penalty per point by which the enemies' next intents (total) could exceed the witch's health.
var w_lethal_threat: float = 1.0

## Optional property overrides applied to every new planner (sim experiments: {"w_kill": 3.0}).
static var overrides: Dictionary = {}

var _nodes: int = 0
var _seen: Dictionary[String, bool] = {}
var _best_score: float = -INF
var _best_path: Array[Dictionary] = []
## The player turn being planned; a state past it (the turn ended by itself) is a leaf.
var _root_turn: int = 0


func _init() -> void:
	for property: String in overrides:
		set(property, overrides[property])


## Returns the best plan for the current turn as an ordered list of
## {type: CombatAction.Type, card: CardData, target: int, hand_after: String}; empty means "end the turn now".
## target is the index in [member CombatEngine.enemies] (at that step) a PLAY aims at, -1 = keep the aim; use
## [method target_of] to turn it into a combatant of the real engine.
func plan(engine: CombatEngine, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var root: CombatEngine = engine.clone()
	root.rng.seed = rng.randi()
	root._shuffle(root.draw_pile)
	_nodes = 0
	_seen.clear()
	_best_score = -INF
	_best_path = []
	_root_turn = root.turn
	_search(root, [])
	return _best_path


func _search(state: CombatEngine, path: Array[Dictionary]) -> void:
	if _nodes >= max_nodes:
		return
	var key: String = _key(state)
	if _seen.has(key):
		return
	_seen[key] = true
	_nodes += 1
	# Tie-break: prefer playing cards over holding them (a hand that changes nothing the score sees would
	# otherwise never cycle, now that the mana pool refills every turn).
	var score: float = _evaluate(state) + 0.01 * _plays_in(path)
	if score > _best_score:
		_best_score = score
		_best_path = path.duplicate()
	if not CombatBot.same_turn(state, _root_turn):
		return
	var tried: Dictionary[CardData, bool] = {}
	# Plays first (cheap cards first; the engine accepts any combination), then sacrifices.
	var order: Array[int] = []
	for i: int in state.hand.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return state.hand[a].cost < state.hand[b].cost)
	# Aimed plays come after every plain play and sacrifice: with the node cap, the plain search keeps its budget
	# and re-aiming uses what is left.
	var aimable: Array[CardData] = []
	for i: int in order:
		var card: CardData = state.hand[i]
		if tried.has(card):
			continue
		tried[card] = true
		if state.can_play(i):
			var next: CombatEngine = state.clone()
			next.play_card(next.hand.find(card))
			_descend(next, path, CombatAction.Type.PLAY, card)
			if search_aims and state.aim_matters(card):
				aimable.append(card)
		var sac: CombatEngine = state.clone()
		sac.sacrifice_card(sac.hand.find(card))
		_descend(sac, path, CombatAction.Type.SACRIFICE, card)
	var current: Combatant = state.aimed_enemy()
	for card: CardData in aimable:
		for t: int in state.enemies.size():
			if state.enemies[t] == current:
				continue
			var aimed: CombatEngine = state.clone()
			aimed.play_card(aimed.hand.find(card), aimed.enemies[t])
			_descend(aimed, path, CombatAction.Type.PLAY, card, t)


func _descend(next: CombatEngine, path: Array[Dictionary], type: CombatAction.Type, card: CardData, target: int = -1) -> void:
	var step: Array[Dictionary] = path.duplicate()
	step.append({"type": type, "card": card, "target": target, "hand_after": hand_signature(next)})
	_search(next, step)


## The real engine's enemy a plan step aims at (null = keep the aim, or the enemy is gone).
static func target_of(engine: CombatEngine, step: Dictionary) -> Combatant:
	var t: int = int(step.get("target", -1))
	return engine.enemies[t] if t >= 0 and t < engine.enemies.size() else null


static func _plays_in(path: Array[Dictionary]) -> int:
	var n: int = 0
	for step: Dictionary in path:
		if int(step["type"]) == CombatAction.Type.PLAY:
			n += 1
	return n


static func hand_signature(engine: CombatEngine) -> String:
	var names: PackedStringArray = []
	for card: CardData in engine.hand:
		names.append(card.display_name)
	names.sort()
	return ",".join(names)


func _key(s: CombatEngine) -> String:
	var parts: PackedStringArray = [hand_signature(s), str(s.mana), str(s.witch.health), str(s.witch.block), str(s.draw_pile.size()), "aim%d" % s.enemies.find(s.aimed_enemy())]
	parts.append(_statuses_key(s.witch))
	for e: Combatant in s.enemies:
		# Statuses (sleep, charm, restless), phase and intent are part of the state: a play that only
		# sleeps or charms an enemy must not be merged with one that leaves it awake.
		parts.append("%d/%d/p%d/a%d/%s" % [e.health, e.block, e.phase, e.action_index, _statuses_key(e)])
	for entry: SequenceEntry in s.sequence.entries:
		parts.append(entry.display_name() + str(entry.cost))
	return "|".join(parts)


static func _statuses_key(c: Combatant) -> String:
	var ids: PackedStringArray = []
	for status: StatusEffect in c.statuses:
		ids.append("%s%d" % [status.id, status.duration])
	ids.sort()
	return ",".join(ids)


## Score of the state after the player ends the turn here and the enemies act.
func _evaluate(state: CombatEngine) -> float:
	var sim: CombatEngine = state.clone()
	if CombatBot.same_turn(sim, _root_turn):
		sim.end_turn()
	if sim.outcome == CombatEngine.Outcome.WON:
		return 100000.0 + sim.witch.health * 10.0 - sim.turn
	if sim.outcome == CombatEngine.Outcome.LOST:
		return -100000.0
	var score: float = w_witch_health * sim.witch.health
	score -= w_low_health * maxi(0, low_health_threshold - sim.witch.health)
	var threat: int = 0
	for foe: Combatant in sim.enemies:
		score -= w_enemy_health * (foe.health + foe.block)
		var next_damage: int = sim.intent_damage(foe)
		threat += next_damage
		score -= w_next_threat * next_damage
	score -= w_lethal_threat * maxi(0, threat - sim.witch.health + 1)
	for foe: Combatant in sim.fallen:
		score += w_kill + 0.5 * foe.max_health
	return score

