class_name CombatSceneDriver
extends RefCounted
## Helpers for tests that play a fight through the real combat scene API (the same code path as the UI).

const K = preload("res://tests/support/combat_test_kit.gd")


## Request for a fight against in-memory enemies.
static func request(deck: Array[CardData], foes: Array[EnemyData], health: int = 40, rng_seed: int = 3) -> CombatRequest:
	var enc := EncounterData.new()
	enc.enemies = foes
	var req := CombatRequest.new()
	req.encounter = enc
	req.deck = deck
	req.health = health
	req.max_health = health
	req.rng_seed = rng_seed
	return req


## Payload that plays instantly and stays on the scene after the fight. Scene tests always fight with fixed rules
## ([param settings], or a fresh [CombatSettings] when null), never the designer's live `combat_settings.tres`, so
## tuning it cannot break them.
static func payload(req: CombatRequest, instant: bool = true, auto_return: bool = false, settings: CombatSettings = null) -> Dictionary:
	var out: Dictionary = {
		SceneRouter.KEY_COMBAT_REQUEST: req,
		CombatScene.KEY_INSTANT: instant,
		CombatScene.KEY_AUTO_RETURN: auto_return,
	}
	out[CombatScene.KEY_SETTINGS] = settings if settings != null else CombatSettings.new()
	return out


## Plays one player turn through the scene: extend the chain with the cheapest card that fits, sacrifice a
## card that cannot extend (or the dearest one) when nothing is playable, then end the turn (unless it
## ended by itself). Every play is aimed as [method aim_for] says (chain aim). Returns the number of actions
## taken. Needs instant playback (no waiting).
static func play_chain_turn(scene: CombatScene) -> int:
	var engine: CombatEngine = scene.get_engine()
	var turn: int = engine.turn
	var actions: int = 0
	var guard: int = 0
	while CombatBot.same_turn(engine, turn) and guard < 40:
		guard += 1
		var best: int = -1
		for i: int in engine.hand.size():
			var cost: int = engine.live_cost(engine.hand[i])
			if cost <= engine.mana and engine.sequence.would_extend(engine.hand[i]) and (best < 0 or cost < engine.live_cost(engine.hand[best])):
				best = i
		if best >= 0:
			scene.play_hand_card(best, aim_for(engine, engine.hand[best]))
			actions += 1
			continue
		# Nothing playable: sacrifice a card to gain mana if a card is waiting for it.
		var wanted: int = -1
		for i: int in engine.hand.size():
			if engine.live_cost(engine.hand[i]) > engine.mana and engine.sequence.would_extend(engine.hand[i]):
				wanted = i
				break
		if wanted < 0 or engine.hand.size() < 2:
			# Stuck behind the top of the ladder: play the cheapest affordable card (breaks the sequence),
			# or sacrifice the dearest card to afford the cheapest one.
			var cheapest: int = -1
			var dearest: int = -1
			for i: int in engine.hand.size():
				if cheapest < 0 or engine.live_cost(engine.hand[i]) < engine.live_cost(engine.hand[cheapest]):
					cheapest = i
				if dearest < 0 or engine.live_cost(engine.hand[i]) > engine.live_cost(engine.hand[dearest]):
					dearest = i
			if cheapest >= 0 and engine.live_cost(engine.hand[cheapest]) <= engine.mana:
				scene.play_hand_card(cheapest, aim_for(engine, engine.hand[cheapest]))
			elif engine.hand.size() >= 2 and dearest != cheapest and engine.mana < engine.live_cost(engine.hand[cheapest]):
				scene.sacrifice_hand_card(dearest)
			else:
				break
			actions += 1
			continue
		var fodder: int = -1
		for i: int in engine.hand.size():
			if i != wanted and (fodder < 0 or not engine.sequence.would_extend(engine.hand[i]) or engine.live_cost(engine.hand[i]) > engine.live_cost(engine.hand[fodder])):
				fodder = i
		scene.sacrifice_hand_card(fodder)
		actions += 1
	if CombatBot.same_turn(engine, turn):
		scene.end_turn()
	return actions + 1


## Where the driver aims a play of [param card] (index in engine.enemies, -1 keeps the aim): when aiming matters
## (see [method CombatEngine.aim_matters]) the living enemy with the least health and block, focusing kills like
## the bots do; ties keep the current aim.
static func aim_for(engine: CombatEngine, card: CardData) -> int:
	if not engine.aim_matters(card):
		return -1
	var current: Combatant = engine.aimed_enemy()
	var best: Combatant = current
	for enemy: Combatant in engine.enemies:
		if enemy.health + enemy.block < best.health + best.block:
			best = enemy
	return -1 if best == current else engine.enemies.find(best)


## Plays turns until the fight ends or [param max_turns] pass.
static func play_until_over(scene: CombatScene, max_turns: int = 40) -> int:
	var turns: int = 0
	while not scene.get_engine().is_over() and turns < max_turns:
		play_chain_turn(scene)
		turns += 1
	return turns
