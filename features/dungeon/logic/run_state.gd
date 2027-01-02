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
## Rare card picks won from minibosses and not yet taken or skipped (they open after the level offers).
var rare_offers_pending: int = 0
## Rarity pity of the level-up offers ([RarityPity]): settled offers in a row with no uncommon / no rare.
var rarity_pity := RarityPity.new()
## Sacrificial wells fed this run (their map node ids, [WellRules]).
var wells_fed: Array[StringName] = []
## Shop stock per shop node id (cards still for sale), so reopening the shop shows the same cards.
var shop_stocks: Dictionary[StringName, Array] = {}
## Cards removed at shops this run (each removal may cost more than the last).
var shop_removals: int = 0
## Free rerolls spent this run (Keen Eye gives [member FamiliarModifiers.rerolls]): level-up offers and the bone shop
## stock share them.
var rerolls_used: int = 0
## Second Wind already saved the witch this run (once per run).
var second_wind_used: bool = false
## The run is over (won, lost, or she went home early: then [member won] is false too); it must not be played further.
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


#region Save
## The run as saved data (the "run" block of [RunSave]); `{}` when a card cannot be saved (no path, no merge recipe).
## The rng seed and state are Strings: they are 64-bit ints and a JSON number holds 53 bits.
func to_dict() -> Dictionary:
	var deck_refs: Array = []
	for card: CardData in deck:
		var ref: Variant = CardRefs.encode(card)
		if ref == null:
			return {}
		deck_refs.append(ref)
	var stocks: Dictionary = {}
	for node_id: StringName in shop_stocks:
		var refs: Array = []
		for card: CardData in shop_stocks[node_id]:
			var ref: Variant = CardRefs.encode(card)
			if ref == null:
				return {}
			refs.append(ref)
		stocks[String(node_id)] = refs
	var perks: Array[String] = []
	for id: StringName in used_perks:
		if used_perks[id]:
			perks.append(String(id))
	var drops: Dictionary = {}
	for id: StringName in gained:
		drops[String(id)] = gained[id]
	return {
		"rng": {"seed": str(rng.seed), "state": str(rng.state)},
		"deck": deck_refs,
		"health": health,
		"base_max_health": base_max_health,
		"current_node": String(current_node_id),
		"visited": _strings(visited),
		"used_perks": perks,
		"gained": drops,
		"substance_gained": substance_gained,
		"bones": bones,
		"bones_gained": bones_gained,
		"levels_offered": levels_offered,
		"rare_offers_pending": rare_offers_pending,
		"uncommon_pity": rarity_pity.uncommon,
		"rare_pity": rarity_pity.rare,
		"wells_fed": _strings(wells_fed),
		"shop_stocks": stocks,
		"shop_removals": shop_removals,
		"rerolls_used": rerolls_used,
		"second_wind_used": second_wind_used,
	}


## Rebuilds a run from [method to_dict] data over [param map]. Returns `{"error": String, "run": RunState}`: the error
## is "" and the run set, or the reason the data cannot be used and a null run. Strict: a wrong type, an id the map or
## the ingredients do not know, a card that is gone, or a path through the map that is not a forward chain refuses the
## whole run. Max HP is recomputed from [param mods] (the stars lit now), so a retuned star still applies; the data is
## never modified. [param mods] may be null.
static func parse(d: Dictionary, map: DungeonMapData, mods: FamiliarModifiers) -> Dictionary:
	var r := SaveReader.new(d)
	var rng_data := SaveReader.new(r.dictionary("rng"))
	var rng_seed: int = rng_data.big_int("seed")
	var rng_state: int = rng_data.big_int("state")
	if not rng_data.error.is_empty():
		r.fail("rng: " + rng_data.error)
	var deck_cards: Array[CardData] = r.cards("deck")
	if r.error.is_empty() and deck_cards.is_empty():
		r.fail("deck is empty")
	var life: int = r.integer("health", 1)
	var base_hp: int = r.integer("base_max_health", 1)
	var substance: int = r.integer("substance_gained", 0)
	var bone_count: int = r.integer("bones", 0)
	var bones_total: int = r.integer("bones_gained", 0)
	var offered: int = r.integer("levels_offered", 0)
	var rare_pending: int = r.integer("rare_offers_pending", 0)
	# Added after SAVE_VERSION 9: a run saved before has no pity yet.
	var uncommon_pity: int = r.integer("uncommon_pity", 0) if d.has("uncommon_pity") else 0
	var rare_pity: int = r.integer("rare_pity", 0) if d.has("rare_pity") else 0
	var removals: int = r.integer("shop_removals", 0)
	var rerolled: int = r.integer("rerolls_used", 0)
	var wind_spent: bool = r.boolean("second_wind_used")
	var node_id := StringName(r.text("current_node"))
	var visited_ids: Array[StringName] = r.ids("visited")
	var perk_ids: Array[StringName] = r.ids("used_perks")
	var well_ids: Array[StringName] = r.ids("wells_fed")
	var drops: Dictionary[StringName, int] = r.counts("gained", GameStateCodec.known_ingredient_ids())
	var stocks: Dictionary[StringName, Array] = {}
	var raw_stocks: Dictionary = r.dictionary("shop_stocks")
	if r.error.is_empty():
		for raw_id: Variant in raw_stocks:
			var stock_reader := SaveReader.new({"stock": raw_stocks[raw_id]})
			var stock: Array[CardData] = stock_reader.cards("stock")
			if typeof(raw_id) != TYPE_STRING or not stock_reader.error.is_empty():
				r.fail("shop_stocks has a bad entry")
				break
			var shop: MapNodeData = map.get_node_data(StringName(raw_id))
			if shop == null or shop.kind != MapNodeData.Kind.SHOP:
				r.fail("shop_stocks: %s is not a shop" % raw_id)
				break
			stocks[StringName(raw_id)] = stock
	if r.error.is_empty():
		r.fail(_map_problem(map, node_id, visited_ids, perk_ids, well_ids))
	if not r.error.is_empty():
		return {"error": r.error, "run": null}

	var run := RunState.new()
	run.map = map
	run.familiar_mods = mods
	run.deck = deck_cards
	run.base_max_health = base_hp
	run.max_health = maxi(base_hp + (mods.max_health_bonus if mods != null else 0), 1)
	run.health = mini(life, run.max_health)
	run.current_node_id = node_id
	run.visited = visited_ids
	for id: StringName in perk_ids:
		run.used_perks[id] = true
	run.gained = drops
	run.substance_gained = substance
	run.bones = bone_count
	run.bones_gained = bones_total
	run.levels_offered = offered
	run.rare_offers_pending = rare_pending
	run.rarity_pity.uncommon = uncommon_pity
	run.rarity_pity.rare = rare_pity
	run.wells_fed = well_ids
	run.shop_stocks = stocks
	run.shop_removals = removals
	run.rerolls_used = rerolled
	run.second_wind_used = wind_spent
	# Seed first, state last: setting the seed resets the state.
	run.rng.seed = rng_seed
	run.rng.state = rng_state
	return {"error": "", "run": run}


## The run, or null when [param d] cannot be used (see [method parse] for why).
static func from_dict(d: Dictionary, map: DungeonMapData, mods: FamiliarModifiers) -> RunState:
	return parse(d, map, mods)["run"]


## Why the map position of a saved run is impossible ("" when fine): every id exists on the map, perks are perk nodes,
## wells have a well spot, and the visited nodes are a forward chain from a start node ending at the current node.
static func _map_problem(map: DungeonMapData, current: StringName, visited_ids: Array[StringName],
		perk_ids: Array[StringName], well_ids: Array[StringName]) -> String:
	if map == null:
		return "no map"
	if map.get_node_data(current) == null:
		return "unknown node %s" % current
	if visited_ids.is_empty() or visited_ids.back() != current:
		return "visited does not end at the current node"
	for i: int in visited_ids.size():
		var node: MapNodeData = map.get_node_data(visited_ids[i])
		if node == null:
			return "unknown node %s" % visited_ids[i]
		if i == 0:
			var starts: Array[MapNodeData] = map.get_start_nodes()
			if not starts.has(node):
				return "visited does not start at a start node"
		elif not map.get_next_nodes(visited_ids[i - 1]).has(node):
			return "visited is not a forward chain at %s" % node.id
	for id: StringName in perk_ids:
		var node: MapNodeData = map.get_node_data(id)
		if node == null or not node.is_perk():
			return "used perk %s is not a perk node" % id
	for id: StringName in well_ids:
		var node: MapNodeData = map.get_node_data(id)
		if node == null or not node.can_have_well():
			return "fed well %s is not a well" % id
	return ""


static func _strings(ids: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in ids:
		out.append(String(id))
	return out
#endregion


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
	return familiar_mods.to_witch_passives(second_wind_used) if familiar_mods != null else WitchPassives.new()


## A fight reported that Second Wind saved the witch: it is spent for the rest of the run.
func spend_second_wind() -> void:
	second_wind_used = true
#endregion


#region Obi's stars in the run (Keen Eye, Lucky Basket, Bone Hoard)
## Free rerolls the run has left (Keen Eye).
func rerolls_left() -> int:
	return maxi((familiar_mods.rerolls if familiar_mods != null else 0) - rerolls_used, 0)


## Whether the run has the star at all (the reroll buttons show only then).
func has_rerolls() -> bool:
	return familiar_mods != null and familiar_mods.rerolls > 0


## Spends one free reroll. False (nothing spent) when none is left.
func use_reroll() -> bool:
	if rerolls_left() <= 0:
		return false
	rerolls_used += 1
	return true


## Extra bones per defeated enemy of an encounter (Bone Hoard).
func bones_per_enemy_bonus() -> int:
	return familiar_mods.bones_per_enemy if familiar_mods != null else 0


## [param bundle] of one gathering press with Lucky Basket's extra ingredients: the bonus goes onto the spot's first
## ingredient (the original is untouched). The same bundle back without the star or when it is empty.
func with_gather_bonus(bundle: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var extra: int = familiar_mods.gather_bonus if familiar_mods != null else 0
	if extra <= 0 or bundle.is_empty():
		return bundle
	var out: Dictionary[StringName, int] = bundle.duplicate()
	var first: StringName = out.keys()[0]
	out[first] += extra
	return out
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


## Whether the cauldron has something to brew: two cards of different types that [method CardMerger.can_pair] accepts.
func can_merge() -> bool:
	return CardMerger.has_valid_pair(deck)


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
## Bones a won [param encounter] gives: [param per_enemy] (plus Bone Hoard's [param bonus_per_enemy]) for every enemy
## in it; spawned enemies are not in the encounter, so they give none.
static func bones_for_encounter(encounter: EncounterData, per_enemy: int, bonus_per_enemy: int = 0) -> int:
	if encounter == null:
		return 0
	return encounter.enemies.size() * (maxi(per_enemy, 0) + maxi(bonus_per_enemy, 0))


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


## One level's card offer was given (taken or skipped). [param offer]: the cards it showed, recorded by the rarity pity
## ([RarityPity]); leave it empty for an offer that must not move the pity (the forced Moonlight first offer).
func mark_level_offered(offer: Array[CardData] = []) -> void:
	levels_offered += 1
	rarity_pity.record(offer)


## A miniboss fell: one pick of rare cards is owed (see [method DungeonRun]'s offers).
func add_rare_offer() -> void:
	rare_offers_pending += 1


## One rare pick was given (taken or skipped).
func mark_rare_offered() -> void:
	rare_offers_pending = maxi(rare_offers_pending - 1, 0)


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
