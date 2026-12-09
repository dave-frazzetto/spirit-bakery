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
## Crafted good (recipe id) -> count.
var crafted_goods: Dictionary[StringName, int] = {}
## The player's persistent deck. A dungeon run works on a copy (SDD 8.2).
var deck: Array[CardData] = []
var max_health: int = 40
## Familiar id -> bond level.
var familiars: Dictionary[StringName, int] = {}
## Familiar id -> lit star ids (each value an Array[StringName]; PRD familiar-constellations). Changed through
## StarChart (core/familiars) via [method set_lit_stars]; permanent for the game, only New Game clears it.
var familiar_stars: Dictionary[StringName, Array] = {}
## Owned bakery upgrade ids (PRD bakery-day-loop FR-12); bought through UpgradeShop.
var bakery_upgrades: Array[StringName] = []
## Today's spirits' orders, in board order (built by DayCycle.start_day; runtime objects, recipes shared).
var current_orders: Array[CustomerOrder] = []
## Story flags, for example &"intro_seen".
var story_flags: Dictionary[StringName, bool] = {}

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
## Seeds the daily orders and openings; randomized by New Game.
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
## Today's shop log, in the order things happened: orders collected or failed, cafe guests' bubbles served or failed,
## happy bonuses (DayCycle.record_shop_entry). Today's order i is collected when an ORDER entry has order_index i.
## Cleared by DayCycle.start_day; the day's summary is built from it at sleep.
var shop_log: Array[ShopCustomer] = []
## Yesterday's sales, shown on waking; null when there is nothing to show (the kitchen clears it after showing).
var last_day_summary: DaySummary = null
## True once the orders board was shown today.
var orders_board_seen_today: bool = false
## The planned shift between Pastry Time and the results screen. Its
## ingredients are still in [member ingredients]. Not saved.
var pending_shift: ShiftPlan = null
## The finished shift, set by the rhythm scene when the song ends. Not saved.
var last_shift_result: ShiftResult = null
## Last measured calibration offset (seconds), the fallback when a calibration
## has too few presses. Session only, never saved.
var last_calibration_offset_sec: float = 0.0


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
	crafted_goods = {}
	deck = config.get_starting_cards()
	max_health = config.max_health
	familiars = config.starting_familiars.duplicate()
	var had_stars: Array[StringName] = []
	had_stars.assign(familiar_stars.keys())
	familiar_stars = {}
	for familiar_id: StringName in had_stars:
		EventBus.familiar_stars_changed.emit(familiar_id)
	bakery_upgrades = []
	current_orders = []
	story_flags = {}
	compost = {}
	shift_locked = false
	pending_shift = null
	last_shift_result = null
	last_calibration_offset_sec = 0.0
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


func add_ingredient(id: StringName, amount: int) -> void:
	assert(amount >= 0, "use remove_ingredient to remove")
	ingredients[id] = get_ingredient_count(id) + amount
	EventBus.ingredients_changed.emit()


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
	EventBus.ingredients_changed.emit()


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


## Moves every crafted good to the compost bin (keyed by recipe id) and returns what moved.
func compost_all_crafted_goods() -> Dictionary[StringName, int]:
	var moved: Dictionary[StringName, int] = {}
	for id: StringName in crafted_goods:
		if crafted_goods[id] > 0:
			moved[id] = crafted_goods[id]
			compost[id] = get_compost_count(id) + crafted_goods[id]
	crafted_goods = {}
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
## Lit star ids of [param familiar_id] (a typed copy; empty when none).
func get_lit_stars(familiar_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(familiar_stars.get(familiar_id, []))
	return out


## Replaces the lit star ids of [param familiar_id] (stored as a copy) and emits familiar_stars_changed.
func set_lit_stars(familiar_id: StringName, star_ids: Array[StringName]) -> void:
	if star_ids.is_empty():
		familiar_stars.erase(familiar_id)
	else:
		familiar_stars[familiar_id] = star_ids.duplicate()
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
## Plain-data snapshot for saving. Cards are stored by resource path.
func to_dict() -> Dictionary:
	var deck_paths: Array[String] = []
	for card: CardData in deck:
		deck_paths.append(card.resource_path)
	var orders: Array[Dictionary] = []
	for order: CustomerOrder in current_orders:
		orders.append({"recipe": String(order.recipe_id()), "quantity": order.quantity,
				"customer": order.customer_name})
	return {
		"day": day,
		"obols": obols,
		"popularity": popularity,
		"ingredients": ingredients.duplicate(),
		"crafted_goods": crafted_goods.duplicate(),
		"deck": deck_paths,
		"max_health": max_health,
		"familiars": familiars.duplicate(),
		"familiar_stars": familiar_stars.duplicate(true),
		"bakery_upgrades": bakery_upgrades.duplicate(),
		"current_orders": orders,
		"story_flags": story_flags.duplicate(),
		"compost": compost.duplicate(),
		"shift_locked": shift_locked,
		"world_seed": world_seed,
		"door_used_today": door_used_today,
		"shop_open": shop_open,
		"shop_session_done_today": shop_session_done_today,
		"orders_collected": DayCycle.collected_order_indices(),
		"orders_board_seen_today": orders_board_seen_today,
	}
#endregion
