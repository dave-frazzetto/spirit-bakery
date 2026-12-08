class_name Garden
extends RefCounted
## The kitchen garden (PRD bakery-day-loop FR-15, Open Garden): each morning it turns every
## [member GardenConfig.compost_per_ingredient] compost items into one random garden ingredient, up to
## [member GardenConfig.max_ingredients_per_day], removing the compost used. Node-free; DayCycle.sleep applies it.

const CONFIG_PATH := "res://data/bakery/garden_config.tres"

## Tests inject an in-memory config here; null reads the designer file above.
static var config_override: GardenConfig = null


static func config() -> GardenConfig:
	if config_override != null:
		return config_override
	return load(CONFIG_PATH) as GardenConfig if ResourceLoader.exists(CONFIG_PATH) else GardenConfig.new()


static func reset_overrides() -> void:
	config_override = null


## One morning's harvest from [param compost] (id -> count, ingredients or pastries): returns
## `{"used": Dictionary[StringName, int], "gained": Dictionary[StringName, int]}`. Compost is used from the first
## keys first; nothing grows without garden ingredients. [param compost] is not changed.
static func harvest(compost: Dictionary[StringName, int], p_config: GardenConfig,
		rng: RandomNumberGenerator) -> Dictionary:
	var used: Dictionary[StringName, int] = {}
	var gained: Dictionary[StringName, int] = {}
	var result: Dictionary = {"used": used, "gained": gained}
	if p_config == null or rng == null:
		return result
	var pool: Array[IngredientData] = []
	for ingredient: IngredientData in p_config.ingredients:
		if ingredient != null and ingredient.id != &"":
			pool.append(ingredient)
	var per: int = maxi(p_config.compost_per_ingredient, 1)
	if pool.is_empty():
		return result
	var total: int = 0
	for id: StringName in compost:
		total += maxi(compost[id], 0)
	@warning_ignore("integer_division")
	var grown: int = mini(total / per, maxi(p_config.max_ingredients_per_day, 0))
	if grown <= 0:
		return result
	var to_use: int = grown * per
	for id: StringName in compost:
		if to_use <= 0:
			break
		var take: int = mini(maxi(compost[id], 0), to_use)
		if take > 0:
			used[id] = take
			to_use -= take
	for i: int in grown:
		var picked: IngredientData = pool[rng.randi_range(0, pool.size() - 1)]
		gained[picked.id] = gained.get(picked.id, 0) + 1
	return result
