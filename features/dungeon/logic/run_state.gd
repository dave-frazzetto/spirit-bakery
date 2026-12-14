class_name RunState
extends RefCounted
## Everything that belongs to one dungeon run (SDD 8.2). Node-free so it can be
## unit tested. It rides through SceneRouter payloads under
## [constant SceneRouter.KEY_RUN] because the router frees the map scene on every
## switch.
##
## The run works on a COPY of the persistent deck: merges, removals and reward
## cards only touch [member deck]. [member GameState.deck] is never written.

## The map being walked. May be null for a perk scene started on its own.
var map: DungeonMapData
## Run copy of the deck (the CardData resources themselves are shared, never mutated).
var deck: Array[CardData] = []
var health: int = 40
## Max health = [member base_max_health] + the lit stars' bonus.
var max_health: int = 40
## Max health before the stars' bonus (the witch's base, [member GameState.max_health] when the run started).
var base_max_health: int = 40
## Node the witch stands on; empty before the first node is entered.
var current_node_id: StringName = &""
var visited: Array[StringName] = []
## Perk nodes already used (id -> true), so a perk works once per visit.
var used_perks: Dictionary[StringName, bool] = {}
## Ingredients dropped so far this run (ingredient id -> count), for the summary.
var gained: Dictionary[StringName, int] = {}
## Substance won this run (it is also added to GameState the moment it is won).
var substance_gained: int = 0
## Bones: the run's currency, earned per defeated enemy and spent in the shop. They stay in the dungeon.
var bones: int = 0
## Bones earned this run (spending does not lower it): Obi's EXP ([ObiLevel]) and the summary.
var bones_gained: int = 0
## Obi levels whose card offer was already given (one offer per level gained, see [method pending_level_offers]).
var levels_offered: int = 0
## Sacrificial wells fed this run (their map node ids, [WellRules]).
var wells_fed: Array[StringName] = []
## Shop stock per shop node id (cards still for sale), so reopening the shop shows the same cards.
var shop_stocks: Dictionary[StringName, Array] = {}
## Cards removed at shops this run (each removal may cost more than the last).
var shop_removals: int = 0
## The run is over (won or lost); it must not be played further.
var ended: bool = false
var won: bool = false
## A deck can never shrink below this many cards (the altar refuses).
var min_deck_size: int = 1
var rng := RandomNumberGenerator.new()
## The lit familiar stars' bonuses for this run (PRD familiar-constellations), fixed when it starts; null = none
## (the prologue and perk scenes started on their own).
var familiar_mods: FamiliarModifiers = null


## Starts a run from the persistent state. [param rng_seed] -1 means random. [param mods] (the lit familiar stars)
## adds its max HP bonus on top of [param max_hp] and is kept for the heal after won fights and each fight's
## [WitchPassives].
static func start(map_data: DungeonMapData, source_deck: Array[CardData], max_hp: int, rng_seed: int = -1,
		mods: FamiliarModifiers = null) -> RunState:
	var run := RunState.new()
	run.map = map_data
	run.deck = source_deck.duplicate()
	run.familiar_mods = mods
	run.base_max_health = max_hp
	run.max_health = max_hp + (mods.max_health_bonus if mods != null else 0)
	run.health = run.max_health
	if rng_seed >= 0:
		run.rng.seed = rng_seed
	else:
		run.rng.randomize()
	return run


#region Map progress
## Nodes the witch may enter now: the start nodes, then the successors of the current node.
func get_available_nodes() -> Array[MapNodeData]:
	if map == null or ended:
		return []
	if current_node_id == &"":
		return map.get_start_nodes()
	return map.get_next_nodes(current_node_id)


func can_enter(id: StringName) -> bool:
	for node: MapNodeData in get_available_nodes():
		if node.id == id:
			return true
	return false


## Moves to [param id] when it is reachable (forward-only). Returns false otherwise.
func enter_node(id: StringName) -> bool:
	if not can_enter(id):
		return false
	current_node_id = id
	visited.append(id)
	return true


func get_current_node() -> MapNodeData:
	if map == null or current_node_id == &"":
		return null
	return map.get_node_data(current_node_id)


func has_visited(id: StringName) -> bool:
	return visited.has(id)
#endregion


#region Health
## Health restored by a rest: [param fraction] of max health, rounded down.
static func heal_amount_for(max_hp: int, fraction: float) -> int:
	return int(floor(max_hp * fraction + 0.0001))


## Heals [param amount] without exceeding max health. Returns what was really healed.
func heal(amount: int) -> int:
	var before: int = health
	health = clampi(health + amount, 0, max_health)
	return health - before


## Debug: sets the current health, clamped to 0..max. 0 means the witch is down.
func set_health(value: int) -> void:
	health = clampi(value, 0, max_health)


## Live change of the lit stars ([param mods], null = none): max HP becomes base + the new bonus and current HP moves
## by the same delta (never below 1 for a living witch; a smaller max clamps it). The next fight reads the rest.
func apply_familiar_modifiers(mods: FamiliarModifiers) -> void:
	familiar_mods = mods
	_resize_max_health(base_max_health + (mods.max_health_bonus if mods != null else 0))


## Live change of the base max HP (Debug "Max HP"): the stars' bonus stays on top, current HP moves by the delta.
func set_base_max_health(value: int) -> void:
	base_max_health = maxi(value, 1)
	_resize_max_health(base_max_health + (familiar_mods.max_health_bonus if familiar_mods != null else 0))


func _resize_max_health(new_max: int) -> void:
	var delta: int = new_max - max_health
	max_health = maxi(new_max, 1)
	if health > 0:
		health = clampi(health + delta, 1, max_health)
	else:
		health = 0


func set_health_from_combat(value: int) -> void:
	health = clampi(value, 0, max_health)


## After a won fight: heals the lit stars' [member FamiliarModifiers.heal_after_won_fight] (capped at max health).
## Returns what was really healed.
func heal_after_won_fight() -> int:
	if familiar_mods == null or familiar_mods.heal_after_won_fight <= 0:
		return 0
	return heal(familiar_mods.heal_after_won_fight)


## The witch's bonuses for one fight of this run. Never null: a run without familiar stars (the prologue) gets empty
## passives, so sacrificing stays locked in every dungeon fight until a star unlocks it.
func witch_passives() -> WitchPassives:
	return familiar_mods.to_witch_passives() if familiar_mods != null else WitchPassives.new()
#endregion


#region Deck
func add_card(card: CardData) -> void:
	if card != null:
		deck.append(card)


func can_remove_card() -> bool:
	return deck.size() > min_deck_size


## Removes the card at [param index]. Refuses (returns false) if the deck would
## drop below [member min_deck_size].
func remove_card_at(index: int) -> bool:
	if index < 0 or index >= deck.size() or not can_remove_card():
		return false
	deck.remove_at(index)
	return true


func can_merge() -> bool:
	return deck.size() >= 2


## Replaces the cards at the two indices with [param merged].
func replace_cards(index_a: int, index_b: int, merged: CardData) -> bool:
	if index_a == index_b or merged == null:
		return false
	if index_a < 0 or index_b < 0 or index_a >= deck.size() or index_b >= deck.size():
		return false
	deck.remove_at(maxi(index_a, index_b))
	deck.remove_at(mini(index_a, index_b))
	deck.append(merged)
	return true
#endregion


#region Perks and drops
func is_perk_used(id: StringName) -> bool:
	return used_perks.get(id, false)


func mark_perk_used(id: StringName) -> void:
	used_perks[id] = true


## Remembers substance won, for the end-of-run summary.
func record_substance(amount: int) -> void:
	substance_gained += maxi(amount, 0)


## Remembers drops for the end-of-run summary.
func record_drops(bundle: Dictionary[StringName, int]) -> void:
	for id: StringName in bundle:
		gained[id] = gained.get(id, 0) + bundle[id]


## Everything gained this run per ingredient id: the drops plus the substance won,
## counted under [param substance_id] (empty id: substance left out). For the inventory.
func gains_by_ingredient(substance_id: StringName) -> Dictionary[StringName, int]:
	var gains: Dictionary[StringName, int] = gained.duplicate()
	if substance_id != &"" and substance_gained > 0:
		gains[substance_id] = gains.get(substance_id, 0) + substance_gained
	return gains
#endregion


#region Bones
## Bones a won [param encounter] gives: [param per_enemy] for every enemy in it.
static func bones_for_encounter(encounter: EncounterData, per_enemy: int) -> int:
	if encounter == null:
		return 0
	return encounter.enemies.size() * maxi(per_enemy, 0)


func add_bones(amount: int) -> void:
	bones += maxi(amount, 0)
	bones_gained += maxi(amount, 0)


func can_afford(price: int) -> bool:
	return price >= 0 and bones >= price


## Pays [param price] bones. Returns false (and pays nothing) when they are not enough.
func spend_bones(price: int) -> bool:
	if not can_afford(price):
		return false
	bones -= price
	return true


## Obi's level now ([ObiLevel] over [member bones_gained]).
func obi_level(settings: DungeonSettings) -> int:
	return ObiLevel.level_for(bones_gained, settings)


## Levels gained whose card offer has not been given yet.
func pending_level_offers(settings: DungeonSettings) -> int:
	return maxi(obi_level(settings) - levels_offered, 0)


## One level's card offer was given (taken or skipped).
func mark_level_offered() -> void:
	levels_offered += 1


## Debug: earns exactly the bones that reach the next level. Returns them.
func add_bones_to_next_level(settings: DungeonSettings) -> int:
	var missing: int = ObiLevel.threshold(obi_level(settings) + 1, settings) - bones_gained
	add_bones(missing)
	return missing
#endregion


## Marks the run finished. Returns false if it had already ended.
func finish(did_win: bool) -> bool:
	if ended:
		return false
	ended = true
	won = did_win
	return true
