class_name IngredientDrops
extends RefCounted
## What the dungeon gives for the bakery, from [IngredientDropSettings] (ADR
## ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth). Node-free.
## - A gathering spot's yield (one ingredient, a multiple of 3 units) is rolled once, when its room is built, from the
##   room's depth (map level) and a seed made of the room's own seed and the spot's path: the same room always gives the same, also after Continue.
## - Every enemy of a won fight drops Substance by its fight's role (spawned enemies are not in the encounter: nothing).


## The seed of the spot at [param spot_path] (its path inside the room layout) in a room seeded [param gather_seed].
static func spot_seed(gather_seed: int, spot_path: String) -> int:
	return hash([gather_seed, spot_path])


## What a spot in a room of map level [param level] holds: one ingredient (a rarity by the level's row, then an
## ingredient of it) in an amount by the row's amount weights, always a multiple of [constant GatherSpotState.PRESSES]
## (ADR gathering-spots-take-three-presses-each-giving-a-third). Empty when the settings give nothing to gather.
static func roll_spot(settings: IngredientDropSettings, level: int, seed_value: int) -> Array[IngredientAmount]:
	var parts: Array[IngredientAmount] = []
	if settings == null:
		return parts
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ingredient: IngredientData = pick(settings, level, rng)
	if ingredient == null:
		return parts
	var part := IngredientAmount.new()
	part.ingredient = ingredient
	part.amount = roll_amount(settings.row_for(level), rng)
	parts.append(part)
	return parts


## A spot's amount by [param row]'s amount weights, rounded up to a multiple of [constant GatherSpotState.PRESSES];
## without a row or weights, one set ([constant GatherSpotState.PRESSES] units).
static func roll_amount(row: IngredientDepthRow, rng: RandomNumberGenerator) -> int:
	var weights: Dictionary[int, float] = {}
	if row != null:
		weights = row.amount_weights()
	if weights.is_empty():
		return GatherSpotState.PRESSES
	var amounts: Array[int] = []
	var amount_weights: Array[float] = []
	for key: int in weights:
		amounts.append(key)
		amount_weights.append(weights[key])
	var amount: int = amounts[_weighted(amount_weights, rng)]
	return maxi(GatherSpotState.round_up_to_sets(amount), GatherSpotState.PRESSES)


## One roll: a rarity by the weights of [param level]'s row (only rarities with an ingredient to give), then one
## ingredient of it by [member IngredientData.gather_weight]. Without a usable row, any ingredient of the pool. Null when
## the pool has nothing with a weight.
static func pick(settings: IngredientDropSettings, level: int, rng: RandomNumberGenerator) -> IngredientData:
	var row: IngredientDepthRow = settings.row_for(level)
	var rarities: Array[int] = []
	var weights: Array[float] = []
	if row != null:
		for rarity: int in IngredientData.Rarity.values():
			var weight: float = row.weight_of(rarity)
			if weight > 0.0 and not _of_rarity(settings, rarity).is_empty():
				rarities.append(rarity)
				weights.append(weight)
	var pool: Array[IngredientData] = []
	if rarities.is_empty():
		pool = _of_rarity(settings, -1)
	else:
		pool = _of_rarity(settings, rarities[_weighted(weights, rng)])
	if pool.is_empty():
		return null
	var ingredient_weights: Array[float] = []
	for ingredient: IngredientData in pool:
		ingredient_weights.append(ingredient.gather_weight)
	return pool[_weighted(ingredient_weights, rng)]


## Substance a won fight of [param role] ([enum RoomRules.Role]) with [param enemy_count] enemies (as authored, not the
## spawned ones) drops.
static func substance_for(settings: IngredientDropSettings, role: int, enemy_count: int) -> int:
	if settings == null:
		return 0
	var per_enemy: int = settings.substance_optional
	match role:
		RoomRules.Role.GUARD:
			per_enemy = settings.substance_guard
		RoomRules.Role.MINIBOSS:
			per_enemy = settings.substance_miniboss
		RoomRules.Role.BOSS:
			per_enemy = settings.substance_boss
	return maxi(per_enemy, 0) * maxi(enemy_count, 0)


## The pool's ingredients of [param rarity] with a weight above 0 (-1: of any rarity).
static func _of_rarity(settings: IngredientDropSettings, rarity: int) -> Array[IngredientData]:
	var found: Array[IngredientData] = []
	for ingredient: IngredientData in settings.ingredients:
		if ingredient != null and ingredient.gather_weight > 0.0 and (rarity < 0 or ingredient.rarity == rarity):
			found.append(ingredient)
	return found


## An index into [param weights] drawn by weight (all weights above 0 here).
static func _weighted(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	var roll: float = rng.randf() * total
	for i: int in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return weights.size() - 1
