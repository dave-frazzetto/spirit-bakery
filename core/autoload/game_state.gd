extends Node
## GameState autoload: the single source of persistent data (SDD 5.1).
##
## Plain data, no gameplay rules: saving is writing [method to_dict] to a file.
## Scenes read what they need when they start and write results back when they
## finish. Inventory keys are the stable ids of IngredientData / RecipeData.

const NEW_GAME_CONFIG_PATH := "res://data/new_game.tres"

var day: int = 1
## Obols: the permanent currency (PRD bakery-day-loop FR-9). Only New Game resets them.
var obols: int = 0:
	set(value):
		obols = value
		EventBus.obols_changed.emit(obols)
## Shop-wide popularity (PRD cafe-and-popularity FR-1), from BakerySettings.popularity_min to popularity_max.
## Changed only through Popularity (core/day), which clamps and emits EventBus.popularity_changed.
var popularity: int = 0
## Ingredient id -> count.
var ingredients: Dictionary[StringName, int] = {}
## Ingredient ids found at least once (PRD ingredient-discovery): the first unit of an ingredient added through
## [method add_ingredient] / [method add_ingredients] marks it and emits EventBus.ingredient_discovered (the
## dungeon's first-time reveal, the book's pantry strip). Only New Game clears it; an old save without it loads with
## every ingredient discovered.
var discovered_ingredients: Array[StringName] = []
## Recipe id -> looked at, for the spell book's one-at-a-time appearance of newly known recipes (RecipeDiscovery).
## A recipe is known once the pantry covers one pastry of it, and for good once it is in here:
## absent = its appearance has not played yet, false = shown with the "new" mark, true = looked at.
var recipes_seen: Dictionary[StringName, bool] = {}
## Crafted good (recipe id) -> count.
var crafted_goods: Dictionary[StringName, int] = {}
## Jinxed pastries (recipe id) -> count (PRD pastry-time-timing-bar): a slot whose bake ended jinxed.
## Their own stack, apart from [member crafted_goods]; composted at bedtime like the others. Saved.
var jinxed_goods: Dictionary[StringName, int] = {}
## The player's persistent deck. A dungeon run works on a copy (SDD 8.2).
var deck: Array[CardData] = []
var max_health: int = 40
## How many kinds of ingredient the witch can carry home from a lost run ([NewGameConfig] sets it; an upgrade may raise it).
var carry_home_kinds: int = 3
## Familiar id -> bond level.
var familiars: Dictionary[StringName, int] = {}
## Familiar id -> {star id -> rank, 1 or more} of the stars spent on its chart (PRD familiar-constellations). Changed
## through StarChart (core/familiars) via [method set_star_ranks]; only New Game clears it (a respec empties the ranks).
var familiar_stars: Dictionary[StringName, Dictionary] = {}
## Familiar id -> how many stars were ever bought for its chart (with Obols); sets the next star's price and, minus the
## ranks spent, the unspent stars. A respec never lowers it. Changed through [method set_stars_bought].
var familiar_stars_bought: Dictionary[StringName, int] = {}
## Owned bakery upgrade ids (PRD bakery-day-loop FR-12); bought through UpgradeShop.
var bakery_upgrades: Array[StringName] = []
## Story flags, for example &"intro_seen".
var story_flags: Dictionary[StringName, bool] = {}
## The day of the last spell book onboarding (Obi's recipe tour or a tab reveal, see BookTabs); 0 = never.
var book_last_reveal_day: int = 0

## Night shift (Night Shift SDD 11.8b, 16): ingredient id -> count of spoiled
## ingredients, and recipe id -> pastries left unsold at bedtime. View only, no gameplay use yet.
var compost: Dictionary[StringName, int] = {}
## True once today's preparation (planning + Pastry Time) is done; cleared by DayCycle.start_day (sleep).
var shift_locked: bool = false:
	set(value):
		if shift_locked == value:
			return
		shift_locked = value
		EventBus.shift_lock_changed.emit(shift_locked)
## Seeds the daily random draws (garden); randomized by New Game.
var world_seed: int = 0
## True once today's dungeon expedition started (whatever its outcome); cleared by DayCycle.start_day.
var door_used_today: bool = false:
	set(value):
		if door_used_today == value:
			return
		door_used_today = value
		EventBus.door_lock_changed.emit(door_used_today)
## True once today's Pastry Time ended (DayCycle.open_shop): the shop may hold today's session. Cleared by
## DayCycle.start_day (sleep). See DayCycle.shop_available.
var shop_open: bool = false
## True once today's shop session started (one a day, PRD cafe-and-popularity FR-12); cleared by DayCycle.start_day.
var shop_session_done_today: bool = false
## Today's shop log, in the order things happened: cafe guests' bubbles served or failed,
## happy bonuses (DayCycle.record_shop_entry).
## Cleared by DayCycle.start_day; the day's summary is built from it at sleep.
var shop_log: Array[ShopCustomer] = []
## Yesterday's sales, shown on waking; null when there is nothing to show (the kitchen clears it after showing).
var last_day_summary: DaySummary = null
## The planned shift between Pastry Time and the results screen. Its
## ingredients are still in [member ingredients]. Not saved.
var pending_shift: ShiftPlan = null
## The finished shift, set by the Pastry Time scene after its last bake. Not saved.
var last_shift_result: ShiftResult = null


func _ready() -> void:
	EventBus.run_started.connect(_on_run_started)
	start_new_game()


func _on_run_started() -> void:
	door_used_today = true


## Resets everything to the values in `data/new_game.tres`.
func start_new_game(config: NewGameConfig = null) -> void:
	if config == null and ResourceLoader.exists(NEW_GAME_CONFIG_PATH):
		config = load(NEW_GAME_CONFIG_PATH) as NewGameConfig
	if config == null:
		config = NewGameConfig.new()
	day = 1
	obols = config.starting_obols
	var popularity_before: int = popularity
	popularity = Popularity.clamp_value(DayCycle.bakery_settings().popularity_start)
	if popularity != popularity_before:
		EventBus.popularity_changed.emit(popularity, 0)
	ingredients = {}
	discovered_ingredients = []
	recipes_seen = {}
	crafted_goods = {}
	jinxed_goods = {}
	deck = config.get_starting_cards()
	max_health = config.max_health
	carry_home_kinds = config.carry_home_kinds
	familiars = config.starting_familiars.duplicate()
	var had_stars: Array[StringName] = []
	had_stars.assign(familiar_stars.keys())
	for familiar_id: StringName in familiar_stars_bought:
		if not had_stars.has(familiar_id):
			had_stars.append(familiar_id)
	familiar_stars = {}
	familiar_stars_bought = {}
	for familiar_id: StringName in had_stars:
		EventBus.familiar_stars_changed.emit(familiar_id)
	bakery_upgrades = []
	story_flags = {}
	book_last_reveal_day = 0
	compost = {}
	shift_locked = false
	pending_shift = null
	last_shift_result = null
	world_seed = randi()
	last_day_summary = null
	EventBus.ingredients_changed.emit()
	EventBus.compost_changed.emit()
	EventBus.crafted_goods_changed.emit()
	EventBus.deck_changed.emit()
	DayCycle.start_day()


#region Ingredients
func get_ingredient_count(id: StringName) -> int:
	return ingredients.get(id, 0)


## Every unit of every ingredient owned, substance included (the dungeon HUD's bag count).
func total_ingredient_count() -> int:
	var total: int = 0
	for id: StringName in ingredients:
		total += ingredients[id]
	return total


func add_ingredient(id: StringName, amount: int) -> void:
	assert(amount >= 0, "use remove_ingredient to remove")
	ingredients[id] = get_ingredient_count(id) + amount
	var found: Array[StringName] = _discover({id: amount} as Dictionary[StringName, int])
	EventBus.ingredients_changed.emit()
	_announce_discoveries(found)


## Removes [param amount]; returns false (and changes nothing) if not enough.
func remove_ingredient(id: StringName, amount: int) -> bool:
	var have: int = get_ingredient_count(id)
	if have < amount:
		return false
	if have == amount:
		ingredients.erase(id)
	else:
		ingredients[id] = have - amount
	EventBus.ingredients_changed.emit()
	return true


## Adds a whole bundle (ingredient id -> amount) in one change.
func add_ingredients(bundle: Dictionary[StringName, int]) -> void:
	for id: StringName in bundle:
		ingredients[id] = get_ingredient_count(id) + bundle[id]
	var found: Array[StringName] = _discover(bundle)
	EventBus.ingredients_changed.emit()
	_announce_discoveries(found)


func is_ingredient_discovered(id: StringName) -> bool:
	return discovered_ingredients.has(id)


## Marks every id of [param bundle] with a positive amount as discovered; returns the ids that were new.
func _discover(bundle: Dictionary[StringName, int]) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in bundle:
		if bundle[id] > 0 and id != &"" and not discovered_ingredients.has(id):
			discovered_ingredients.append(id)
			found.append(id)
	return found


func _announce_discoveries(found: Array[StringName]) -> void:
	for id: StringName in found:
		EventBus.ingredient_discovered.emit(id)


## Adds a list of [IngredientAmount] (recipes, dungeon drops) in one change.
func add_ingredient_amounts(amounts: Array[IngredientAmount]) -> void:
	add_ingredients(amounts_to_bundle(amounts))


## Converts [IngredientAmount] entries to an id -> count bundle (duplicates summed).
static func amounts_to_bundle(amounts: Array[IngredientAmount]) -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	for part: IngredientAmount in amounts:
		if part == null or part.ingredient == null:
			continue
		bundle[part.ingredient.id] = bundle.get(part.ingredient.id, 0) + part.amount
	return bundle


## Removes a whole bundle atomically; returns false and changes nothing if any is missing.
func remove_ingredients(bundle: Dictionary[StringName, int]) -> bool:
	for id: StringName in bundle:
		if get_ingredient_count(id) < bundle[id]:
			return false
	for id: StringName in bundle:
		var left: int = get_ingredient_count(id) - bundle[id]
		if left <= 0:
			ingredients.erase(id)
		else:
			ingredients[id] = left
	EventBus.ingredients_changed.emit()
	return true
#endregion


#region Crafted goods
func get_crafted_count(id: StringName) -> int:
	return crafted_goods.get(id, 0)


func add_crafted_good(id: StringName, amount: int = 1) -> void:
	crafted_goods[id] = get_crafted_count(id) + amount
	EventBus.crafted_goods_changed.emit()


## Removes [param amount]; returns false (and changes nothing) if not enough.
func remove_crafted_good(id: StringName, amount: int = 1) -> bool:
	var have: int = get_crafted_count(id)
	if amount < 0 or have < amount:
		return false
	if have == amount:
		crafted_goods.erase(id)
	else:
		crafted_goods[id] = have - amount
	EventBus.crafted_goods_changed.emit()
	return true


func get_jinxed_count(id: StringName) -> int:
	return jinxed_goods.get(id, 0)


func add_jinxed_good(id: StringName, amount: int = 1) -> void:
	jinxed_goods[id] = get_jinxed_count(id) + amount
	EventBus.crafted_goods_changed.emit()


## Removes [param amount] jinxed pastries; returns false (and changes nothing) if not enough.
func remove_jinxed_good(id: StringName, amount: int = 1) -> bool:
	var have: int = get_jinxed_count(id)
	if amount < 0 or have < amount:
		return false
	if have == amount:
		jinxed_goods.erase(id)
	else:
		jinxed_goods[id] = have - amount
	EventBus.crafted_goods_changed.emit()
	return true


## Moves every crafted good, jinxed ones included, to the compost bin (keyed by recipe id) and returns what moved.
func compost_all_crafted_goods() -> Dictionary[StringName, int]:
	var moved: Dictionary[StringName, int] = {}
	for stock: Dictionary[StringName, int] in [crafted_goods, jinxed_goods]:
		for id: StringName in stock:
			if stock[id] > 0:
				moved[id] = moved.get(id, 0) + stock[id]
				compost[id] = get_compost_count(id) + stock[id]
	crafted_goods = {}
	jinxed_goods = {}
	EventBus.crafted_goods_changed.emit()
	EventBus.compost_changed.emit()
	return moved
#endregion


#region Obols
func add_obols(amount: int) -> void:
	if amount != 0:
		obols += amount
#endregion


#region Night shift
func get_compost_count(id: StringName) -> int:
	return compost.get(id, 0)


## Moves every ingredient in the inventory to the compost bin and returns what
## moved (ingredient id -> count). Pastries are untouched. Ids in [param keep]
## (non-spoiling ingredients such as substance) stay in the inventory.
func spoil_all_ingredients(keep: Array[StringName] = []) -> Dictionary[StringName, int]:
	var spoiled: Dictionary[StringName, int] = {}
	var kept: Dictionary[StringName, int] = {}
	for id: StringName in ingredients:
		if ingredients[id] <= 0:
			continue
		if keep.has(id):
			kept[id] = ingredients[id]
			continue
		spoiled[id] = ingredients[id]
		compost[id] = get_compost_count(id) + ingredients[id]
	ingredients = kept
	EventBus.ingredients_changed.emit()
	EventBus.compost_changed.emit()
	return spoiled


## Removes a bundle (id -> amount) from the compost bin, clamped to what is there.
func remove_compost(bundle: Dictionary[StringName, int]) -> void:
	for id: StringName in bundle:
		var left: int = get_compost_count(id) - maxi(bundle[id], 0)
		if left <= 0:
			compost.erase(id)
		else:
			compost[id] = left
	EventBus.compost_changed.emit()


## Adds to the compost bin (ingredient or recipe id).
func add_compost(id: StringName, amount: int) -> void:
	if amount <= 0:
		return
	compost[id] = get_compost_count(id) + amount
	EventBus.compost_changed.emit()
#endregion


#region Familiar stars
## Star id -> rank of the stars spent on [param familiar_id]'s chart (a copy; empty when none).
func get_star_ranks(familiar_id: StringName) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var stored: Dictionary = familiar_stars.get(familiar_id, {})
	for star_id: StringName in stored:
		out[star_id] = stored[star_id]
	return out


## Replaces the star ranks of [param familiar_id] (stored as a copy; ranks of 0 or less are dropped) and emits
## familiar_stars_changed.
func set_star_ranks(familiar_id: StringName, ranks: Dictionary[StringName, int]) -> void:
	var kept: Dictionary = {}
	for star_id: StringName in ranks:
		if ranks[star_id] > 0:
			kept[star_id] = ranks[star_id]
	if kept.is_empty():
		familiar_stars.erase(familiar_id)
	else:
		familiar_stars[familiar_id] = kept
	EventBus.familiar_stars_changed.emit(familiar_id)


## How many stars were ever bought for [param familiar_id]'s chart.
func get_stars_bought(familiar_id: StringName) -> int:
	return familiar_stars_bought.get(familiar_id, 0)


## Sets how many stars were bought for [param familiar_id]'s chart and emits familiar_stars_changed.
func set_stars_bought(familiar_id: StringName, count: int) -> void:
	if count <= 0:
		familiar_stars_bought.erase(familiar_id)
	else:
		familiar_stars_bought[familiar_id] = count
	EventBus.familiar_stars_changed.emit(familiar_id)
#endregion


#region Deck
func set_deck(cards: Array[CardData]) -> void:
	deck = cards.duplicate()
	EventBus.deck_changed.emit()
#endregion


#region Story flags
func get_flag(flag: StringName) -> bool:
	return story_flags.get(flag, false)


func set_flag(flag: StringName, value: bool = true) -> void:
	story_flags[flag] = value
	EventBus.story_flag_changed.emit(flag, value)
#endregion


#region Serialization
## Plain-data snapshot for saving (see GameStateCodec). Cards are stored by resource path. Not saved: pending_shift,
## last_shift_result.
func to_dict() -> Dictionary:
	return GameStateCodec.encode(self)


## Loads a [method to_dict] snapshot. Returns "" on success, else why it was refused; GameState is untouched on failure.
func from_dict(data: Dictionary) -> String:
	return GameStateCodec.decode(data, self)
#endregion
