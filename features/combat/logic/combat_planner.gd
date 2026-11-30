class_name CombatPlanner
extends RefCounted
## Search-based player for the balance simulation (the STRONG bot). For the current player turn it
## explores action sequences (play a card, sacrifice a card, end the turn) on clones of the fight, ends
## the turn on each clone so the enemies really act, and scores the resulting state.
##
## It plays fair: the clone's draw pile is re-shuffled (with the planner's own RNG) so the search never sees
## the real draw order, and what it knows about the enemies is what the player sees (their intents).
## Nodes are de-duplicated by a state key and capped, so a turn is decided well under a second.

## Search budget: states expanded per planning call.
var max_nodes: int = 700
## Weights of the end-of-turn evaluation (after the enemies acted). Sim-only tuning, not game data.
var w_witch_health: float = 1.0
var w_enemy_health: float = 1.0
## Bonus per dead enemy, scaled by its max health (a dead enemy also stops replaying its entry).
var w_kill: float = 6.0
## Weight of the damage the enemies' next intents would deal (before the witch can block it).
var w_next_threat: float = 0.4
## Weight of enemy entries left in the sequence: each would act again on the next extension.
var w_enemy_entry: float = 0.35
## Weight of the damage/block the player's own entries left in the sequence would add per replay.
var w_player_entry: float = 0.15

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


func _init() -> void:
	for property: String in overrides:
		set(property, overrides[property])


## Returns the best plan for the current turn as an ordered list of
## {type: CombatAction.Type, card: CardData, hand_after: String}; empty means "end the turn now".
func plan(engine: CombatEngine, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var root: CombatEngine = engine.clone()
	root.rng.seed = rng.randi()
	root._shuffle(root.draw_pile)
	_nodes = 0
	_seen.clear()
	_best_score = -INF
	_best_path = []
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
	var score: float = _evaluate(state)
	if score > _best_score:
		_best_score = score
		_best_path = path.duplicate()
	if state.is_over():
		return
	var tried: Dictionary[CardData, bool] = {}
	# Plays first (the engine's favourite order is ascending cost: cheap cards first), then sacrifices.
	var order: Array[int] = []
	for i: int in state.hand.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return state.hand[a].cost < state.hand[b].cost)
	for i: int in order:
		var card: CardData = state.hand[i]
		if tried.has(card):
			continue
		tried[card] = true
		if state.can_play(i):
			var next: CombatEngine = state.clone()
			next.play_card(next.hand.find(card))
			_descend(next, path, CombatAction.Type.PLAY, card)
		var sac: CombatEngine = state.clone()
		sac.sacrifice_card(sac.hand.find(card))
		_descend(sac, path, CombatAction.Type.SACRIFICE, card)


func _descend(next: CombatEngine, path: Array[Dictionary], type: CombatAction.Type, card: CardData) -> void:
	var step: Array[Dictionary] = path.duplicate()
	step.append({"type": type, "card": card, "hand_after": hand_signature(next)})
	_search(next, step)


static func hand_signature(engine: CombatEngine) -> String:
	var names: PackedStringArray = []
	for card: CardData in engine.hand:
		names.append(card.display_name)
	names.sort()
	return ",".join(names)


func _key(s: CombatEngine) -> String:
	var parts: PackedStringArray = [hand_signature(s), str(s.mana), str(s.witch.health), str(s.witch.block), str(s.witch.sugar), str(s.draw_pile.size())]
	for e: Combatant in s.enemies:
		parts.append("%d/%d" % [e.health, e.block])
	for entry: SequenceEntry in s.sequence.entries:
		parts.append(entry.display_name() + str(entry.cost))
	return "|".join(parts)


## Score of the state after the player ends the turn here and the enemies act.
func _evaluate(state: CombatEngine) -> float:
	var sim: CombatEngine = state.clone()
	if not sim.is_over():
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
	for entry: SequenceEntry in sim.sequence.entries:
		var value: float = _entry_value(entry, sim)
		if entry.is_enemy():
			score -= w_enemy_entry * value
		else:
			score += w_player_entry * value
	return score


## Rough size of one resolution of an entry: damage + block + heal amounts of its effects.
func _entry_value(entry: SequenceEntry, sim: CombatEngine) -> float:
	var total: float = 0.0
	for effect: CardEffect in entry.effects():
		var dmg: DamageEffect = effect as DamageEffect
		if dmg != null:
			total += dmg.amount
			continue
		var block: BlockEffect = effect as BlockEffect
		if block != null:
			total += block.amount
			continue
		var heal: HealEffect = effect as HealEffect
		if heal != null:
			total += heal.amount
		if effect is ApplyStatusEffect:
			total += 2.0
	return total
