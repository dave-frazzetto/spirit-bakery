class_name IngredientDrops
extends RefCounted
## What the dungeon gives for the bakery: gathering from [IngredientDropSettings], fights from their monsters (ADR
## ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth). Node-free.
## - A gathering spot's yield (one ingredient, a unit for each of its uses) is rolled once, when its room is built, from the
##   room's depth (map level) and a seed made of the room's own seed and the spot's path: the same room always gives the same, also after Continue.
## - A won fight gives every monster's own drop ([member EnemyData.drop_ingredient]): [method fight_drops].


## The seed of the spot at [param spot_path] (its path inside the room layout) in a room seeded [param gather_seed].
static func spot_seed(gather_seed: int, spot_path: String) -> int:
	return hash([gather_seed, spot_path])


## What a spot in a room of map level [param level] holds: one ingredient (a rarity by the level's row, then an
## ingredient of it), one unit for each of its [param uses] (ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total). Empty when the settings give nothing to gather.
static func roll_spot(settings: IngredientDropSettings, level: int, seed_value: int, uses: int) -> Array[IngredientAmount]:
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
	part.amount = maxi(uses, 1)
	parts.append(part)
	return parts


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


## What a won fight gives (ingredient id -> units): every monster written in [param encounter] drops its own ingredient
## ([member EnemyData.drop_ingredient]; ADR every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item).
## Monsters that appeared during the fight are not in the encounter, so they give nothing. Empty for null.
static func fight_drops(encounter: EncounterData) -> Dictionary[StringName, int]:
	var drops: Dictionary[StringName, int] = {}
	if encounter == null:
		return drops
	for enemy: EnemyData in encounter.enemies:
		if enemy != null and enemy.drop_ingredient != null and enemy.drop_amount > 0:
			var id: StringName = enemy.drop_ingredient.id
			drops[id] = drops.get(id, 0) + enemy.drop_amount
	return drops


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
