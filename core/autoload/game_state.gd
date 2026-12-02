extends Node
## GameState autoload: the single source of persistent data (SDD 5.1).
##
## Plain data, no gameplay rules: saving is writing [method to_dict] to a file.
## Scenes read what they need when they start and write results back when they
## finish. Inventory keys are the stable ids of IngredientData / RecipeData.

const NEW_GAME_CONFIG_PATH := "res://data/new_game.tres"

var day: int = 1
var gold: int = 0:
	set(value):
		gold = value
		EventBus.gold_changed.emit(gold)
## Ingredient id -> count.
var ingredients: Dictionary[StringName, int] = {}
## Crafted good (recipe id) -> count.
var crafted_goods: Dictionary[StringName, int] = {}
## The player's persistent deck. A dungeon run works on a copy (SDD 8.2).
var deck: Array[CardData] = []
var max_health: int = 40
## Familiar id -> bond level.
var familiars: Dictionary[StringName, int] = {}
## Bakery upgrade ids (reserved).
var bakery_upgrades: Array[StringName] = []
## Current order ids (reserved).
var current_orders: Array[StringName] = []
## Story flags, for example &"intro_seen".
var story_flags: Dictionary[StringName, bool] = {}

## Night shift (Night Shift SDD 11.8b, 16): ingredient id -> count of spoiled
## ingredients. View only, no gameplay use yet.
var compost: Dictionary[StringName, int] = {}
## True after a shift finished; cleared when a dungeon run ends (win, defeat or abandon).
var shift_locked: bool = false:
	set(value):
		if shift_locked == value:
			return
		shift_locked = value
		EventBus.shift_lock_changed.emit(shift_locked)
## The planned shift between Pastry Time and the results screen. Its
## ingredients are still in [member ingredients]. Not saved.
var pending_shift: ShiftPlan = null
## The finished shift, set by the rhythm scene when the song ends. Not saved.
var last_shift_result: ShiftResult = null
## Last measured calibration offset (seconds), the fallback when a calibration
## has too few presses. Session only, never saved.
var last_calibration_offset_sec: float = 0.0


func _ready() -> void:
	EventBus.run_ended.connect(_on_run_ended)
	start_new_game()


func _on_run_ended(_won: bool) -> void:
	unlock_shift()


## Resets everything to the values in `data/new_game.tres`.
func start_new_game(config: NewGameConfig = null) -> void:
	if config == null and ResourceLoader.exists(NEW_GAME_CONFIG_PATH):
		config = load(NEW_GAME_CONFIG_PATH) as NewGameConfig
	if config == null:
		config = NewGameConfig.new()
	day = 1
	gold = config.starting_gold
	ingredients = {}
	crafted_goods = {}
	deck = config.get_starting_cards()
	max_health = config.max_health
	familiars = config.starting_familiars.duplicate()
	bakery_upgrades = []
	current_orders = []
	story_flags = {}
	compost = {}
	shift_locked = false
	pending_shift = null
	last_shift_result = null
	last_calibration_offset_sec = 0.0
	EventBus.ingredients_changed.emit()
	EventBus.compost_changed.emit()
	EventBus.crafted_goods_changed.emit()
	EventBus.deck_changed.emit()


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
#endregion


#region Night shift
## Allows the next night shift; called when a dungeon run ends (win or defeat).
func unlock_shift() -> void:
	shift_locked = false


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
	return {
		"day": day,
		"gold": gold,
		"ingredients": ingredients.duplicate(),
		"crafted_goods": crafted_goods.duplicate(),
		"deck": deck_paths,
		"max_health": max_health,
		"familiars": familiars.duplicate(),
		"bakery_upgrades": bakery_upgrades.duplicate(),
		"current_orders": current_orders.duplicate(),
		"story_flags": story_flags.duplicate(),
		"compost": compost.duplicate(),
		"shift_locked": shift_locked,
	}
#endregion
