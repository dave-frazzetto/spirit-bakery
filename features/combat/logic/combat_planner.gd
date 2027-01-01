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
## something ([method CombatEngine.aim_matters]), aimed at each other living enemy. The search runs in two passes so
## aiming never costs search quality: first plain plays only ([member max_nodes]), then with aims on a fresh budget
## ([member aim_nodes]); the aimed plan is kept only when it beats the plain one by [member aim_margin].

## Search budget: states expanded per planning call (the plain pass).
var max_nodes: int = 700
## Budget of the second, aimed pass (only with two or more enemies). 0 = no aimed pass.
var aim_nodes: int = 700
## Score an aimed plan must gain over the best plain plan to be chosen.
var aim_margin: float = 2.0
## Also search plays aimed at other enemies (off = always keep the aim; for sim comparisons).
var search_aims: bool = true
## Weights of the end-of-turn evaluation (after the enemies acted). Sim-only tuning, not game data.
## Enemy health counts less than the witch's: with aiming the planner can always trade some witch health for an
## enemy point somewhere, and at 1:1 the one-turn lookahead took those trades and lost more health than without
## aiming (sim, chain-aim slice). Tuned with fight-mode sims, aim on vs search_aims=0.
var w_witch_health: float = 1.0
var w_enemy_health: float = 0.7
## Bonus per dead enemy, scaled by its max health (a dead enemy never acts again).
var w_kill: float = 6.0
## Weight of the damage the enemies' next intents would deal (before the witch can block it).
var w_next_threat: float = 0.4
## Share of the Haunt damage still to come that counts as dealt.
var w_haunt: float = 0.7
## How much an enemy's health (and kill bonus) is scaled by how dangerous it is: weight = 1 - w_threat_focus *
## (1 - its attack rate / the highest attack rate in the fight). With aiming the planner can put damage into any
## enemy; at 0 a point of health on a harmless back-row supporter counts as much as on the main attacker, and the
## one-turn lookahead happily trades witch health for it.
var w_threat_focus: float = 0.8
## Enemy health one shield charge is worth in the score (a charge eats a whole hit; placeholder for slice 4).
var w_shield_hp: float = 4.0

## Below this health every missing point counts [member w_low_health] extra: a careful player trades damage
## for safety when the witch is low (matters across a dungeon run where health carries over).
var low_health_threshold: int = 20
var w_low_health: float = 1.0
## Penalty per point by which the enemies' next intents (total) could exceed the witch's health.
var w_lethal_threat: float = 1.0

## Whom the player goes for while a phase-two partner lives (sim comparisons, `focus=` of run_combat_sim): FREE judges
## every play by itself, OWNER always aims at the enemy that brought the partner, PARTNER at the partner until it is dead.
enum Focus { FREE, OWNER, PARTNER }
var focus: Focus = Focus.FREE

## Optional property overrides applied to every new planner (sim experiments: {"w_kill": 3.0}).
static var overrides: Dictionary = {}

var _nodes: int = 0
var _seen: Dictionary[String, bool] = {}
var _best_score: float = -INF
var _best_path: Array[Dictionary] = []
## The player turn being planned; a state past it (the turn ended by itself) is a leaf.
var _root_turn: int = 0
## The current pass also tries aimed plays.
var _aims: bool = false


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
	_aims = false
	_search(root, [])
	if search_aims and aim_nodes > 0 and focus_target(root) == null and root.enemies.size() > 1:
		# The aimed pass must beat the plain plan by aim_margin: the search scores one guessed draw order, and many
		# more branches find more plans that only look better in that guess.
		var plain_score: float = _best_score
		_best_score += aim_margin
		_aims = true
		_nodes = max_nodes - aim_nodes
		_seen.clear()
		_search(root, [])
		if _best_score == plain_score + aim_margin:
			_best_score = plain_score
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
	order.sort_custom(func(a: int, b: int) -> bool: return state.live_cost(state.hand[a]) < state.live_cost(state.hand[b]))
	# Aimed plays come after every plain play and sacrifice: with the node cap, the plain search keeps its budget
	# and re-aiming uses what is left.
	var aimable: Array[CardData] = []
	var wanted: Combatant = focus_target(state)
	for i: int in order:
		var card: CardData = state.hand[i]
		if tried.has(card):
			continue
		tried[card] = true
		if state.can_play(i):
			var next: CombatEngine = state.clone()
			var at: int = state.enemies.find(wanted) if wanted != null and state.aim_matters(card) else -1
			next.play_card(next.hand.find(card), next.enemies[at] if at >= 0 else null)
			_descend(next, path, CombatAction.Type.PLAY, card, at)
			if _aims and state.aim_matters(card):
				aimable.append(card)
		if state.can_sacrifice(i):
			var sac: CombatEngine = state.clone()
			sac.sacrifice_card(sac.hand.find(card))
			_descend(sac, path, CombatAction.Type.SACRIFICE, card)
	if state.health_sacrifice_worth_trying():
		var paid: CombatEngine = state.clone()
		paid.sacrifice_health()
		_descend(paid, path, CombatAction.Type.SACRIFICE_HEALTH, null)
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


## The enemy [member focus] has the player aim at in [param state], null when it leaves the choice free.
func focus_target(state: CombatEngine) -> Combatant:
	if focus == Focus.FREE:
		return null
	for foe: Combatant in state.enemies:
		if foe.partner != null:
			return foe if focus == Focus.OWNER else foe.partner
	return null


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
	var parts: PackedStringArray = [hand_signature(s), str(s.mana), str(s.witch.health), str(s.witch.block), str(s.draw_pile.size()), "aim%d" % s.enemies.find(s.aimed_enemy()),
			"d%d" % s.cost_discount, "x%d" % s.exile_pile.size(), "L%d" % s.moonlight_locked, "hs%d" % s.hits_stopped,
			"f%d h%d r%d" % [s.fear, s.health_sacrifices, s.recent_loss]]
	parts.append(_statuses_key(s.witch))
	for e: Combatant in s.enemies:
		# Statuses (sleep, tempt, frail), attack bonus, shield charges, phase and intent are part of the state: a play
		# that only sleeps or tempts an enemy (or spends a shield charge) must not be merged with one that does not.
		parts.append("%d/%d/p%d%s/a%d/b%d/s%d/%s" % [e.health, e.block, e.phase, "z" if e.stunned else "", e.action_index, e.attack_bonus,
				e.shield_charges, _statuses_key(e)])
	for entry: SequenceEntry in s.sequence.entries:
		# The chain cost decides what links next; times_resolved matters for Ethereal cards (resolved once), the gate
		# state (lit, unlit, not yet evaluated) for every replay of a spender.
		parts.append("%s%d r%d g%d" % [entry.display_name(), entry.cost, entry.times_resolved,
				(2 if entry.gate_paid else 1) if entry.gate_evaluated else 0])
	return "|".join(parts)


static func _statuses_key(c: Combatant) -> String:
	var ids: PackedStringArray = []
	for status: StatusEffect in c.statuses:
		ids.append("%s%d" % [status.id, status.stacks])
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
	var top_rate: float = 0.0
	if focus_target(sim) == null:
		for foe: Combatant in sim.enemies + sim.fallen:
			top_rate = maxf(top_rate, attack_rate(foe))
	for foe: Combatant in sim.enemies:
		score -= w_enemy_health * _threat_weight(foe, top_rate) * (foe.health + foe.pending_health() + foe.block + w_shield_hp * foe.shield_charges)
		# Haunt still to come counts for part of what it will take (0 without Haunt).
		score += w_haunt * w_enemy_health * _threat_weight(foe, top_rate) * HauntStatus.pending_on(foe)
		var next_damage: int = sim.intent_damage(foe) + sim.intent_poison(foe)
		threat += next_damage
		score -= w_next_threat * next_damage
	score -= w_lethal_threat * maxi(0, threat - sim.witch.health + 1)
	for foe: Combatant in sim.fallen:
		score += _threat_weight(foe, top_rate) * (w_kill + 0.5 * foe.max_health)
	return score


func _threat_weight(foe: Combatant, top_rate: float) -> float:
	if top_rate <= 0.0:
		return 1.0
	return 1.0 - w_threat_focus * (1.0 - attack_rate(foe) / top_rate)


## Average damage per turn [param foe]'s action loop (current phase) deals to its opponents, with its current
## outgoing modifiers (attack bonus, flat statuses, Frail; see [DamageCalc]). Poison it applies to its opponents counts
## as damage (its stacks). Support actions (block, heal, buffs on allies, added cards) count 0.
static func attack_rate(foe: Combatant) -> float:
	var loop: Array[EnemyActionData] = foe._action_loop()
	if loop.is_empty():
		return 0.0
	var total: int = 0
	for action: EnemyActionData in loop:
		total += CombatEngine.action_poison(action)
		for effect: CardEffect in action.effects:
			var dmg: DamageEffect = effect as DamageEffect
			if dmg == null:
				continue
			var rule: Targeting.Rule = effect.target if effect.target != Targeting.Rule.INHERIT else action.target_rule
			if rule in [Targeting.Rule.OPPONENT_FRONT, Targeting.Rule.OPPONENT_SECOND, Targeting.Rule.OPPONENT_BACK,
					Targeting.Rule.OPPONENT_ALL, Targeting.Rule.OPPONENT_BEHIND_FRONT]:
				total += DamageCalc.outgoing(foe, dmg.amount)
	return float(total) / loop.size()

