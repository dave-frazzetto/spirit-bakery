class_name DayCycle
extends RefCounted
## The bakery's day (PRD bakery-day-loop FR-1..FR-3, FR-7, ADR day-cycle-rules-in-core-day, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): the shop's availability, the shop log
## and Go to sleep, as static functions over the GameState autoload.
##
## Nothing is resolved in advance: once Pastry Time is done ([method open_shop]) the witch may open the shop once
## ([method begin_shop_session]); the shop front runs a live [CafeSession] and records what happens through
## [method record_shop_entry] into [member GameState.shop_log]. Every serve moves the shop's popularity
## ([Popularity], PRD cafe-and-popularity FR-4, FR-5): + win when correct, - fail when failed. Callers of [method sleep] then go to the bakery (`SceneRouter.goto(&"bakery")`).

const RECIPE_BOOK_PATH := "res://data/recipe_book.tres"
const BAKERY_SETTINGS_PATH := "res://data/bakery/bakery_settings.tres"
const DRINK_MENU_PATH := "res://data/drinks/drink_menu.tres"

## Tests inject in-memory data here; null reads the designer files above.
static var book_override: RecipeBook = null
static var bakery_settings_override: BakerySettings = null
static var drink_menu_override: DrinkMenu = null

static func book() -> RecipeBook:
	if book_override != null:
		return book_override
	return load(RECIPE_BOOK_PATH) as RecipeBook if ResourceLoader.exists(RECIPE_BOOK_PATH) else RecipeBook.new()


## The cafe, popularity and espresso tunables (ADR bakerysettings-replaces-shopconfig).
static func bakery_settings() -> BakerySettings:
	if bakery_settings_override != null:
		return bakery_settings_override
	if ResourceLoader.exists(BAKERY_SETTINGS_PATH):
		return load(BAKERY_SETTINGS_PATH) as BakerySettings
	return BakerySettings.new()


## Recipe slots of tonight's bake plan: [member BakerySettings.plan_slots] plus the owned upgrades' extra slots
## (PRD bake-plan-slots).
static func plan_slots() -> int:
	return maxi(1, bakery_settings().plan_slots + BakeryModifiers.current().extra_plan_slots)


## Every drink the cafe knows (PRD cafe-and-popularity FR-28).
static func drink_menu() -> DrinkMenu:
	if drink_menu_override != null:
		return drink_menu_override
	return load(DRINK_MENU_PATH) as DrinkMenu if ResourceLoader.exists(DRINK_MENU_PATH) else DrinkMenu.new()


## The drinks of the menu whose required upgrade is owned, in menu order.
static func unlocked_drinks() -> Array[DrinkData]:
	return drink_menu().unlocked(GameState.bakery_upgrades)


## Clears the test overrides.
static func reset_overrides() -> void:
	book_override = null
	bakery_settings_override = null
	drink_menu_override = null


## A new morning: door and table unlocked, shop closed and its session not held yet, an empty shop log.
static func start_day() -> void:
	GameState.door_used_today = false
	GameState.shift_locked = false
	GameState.shop_open = false
	GameState.shop_session_done_today = false
	GameState.shop_log = [] as Array[ShopCustomer]


## Today's Pastry Time is done: the shop may hold today's session (PRD cafe-and-popularity FR-12). Called when the
## night shift result is applied; no customer is resolved here.
static func open_shop() -> void:
	GameState.shop_open = true


## True when the witch can open the shop at its sign today: Pastry Time is done and today's session has not been
## held yet (PRD cafe-and-popularity FR-12).
static func shop_available() -> bool:
	return GameState.shop_open and not GameState.shop_session_done_today


## True when guests could order anything today: a pastry in stock (plain or jinxed) or an unlocked drink.
static func has_something_to_sell() -> bool:
	if not unlocked_drinks().is_empty():
		return true
	for stock: Dictionary[StringName, int] in [GameState.crafted_goods, GameState.jinxed_goods]:
		for id: StringName in stock:
			if stock[id] > 0:
				return true
	return false


## True when tonight's bake could still make something: a known recipe ([RecipeDiscovery.is_known]) whose
## ingredients the pantry covers for at least one pastry.
static func can_bake_tonight() -> bool:
	for recipe: RecipeData in book().recipes:
		if recipe == null or not RecipeDiscovery.is_known(recipe):
			continue
		var covered: bool = true
		for part: IngredientAmount in recipe.ingredients:
			if part != null and part.ingredient != null \
					and GameState.get_ingredient_count(part.ingredient.id) < part.amount:
				covered = false
				break
		if covered:
			return true
	return false


## Marks today's session as held (called when the witch opens the shop, whatever happens next: a session is never
## resumed, ADR live-cafe-session-replaces-the-pre-resolved-shop-opening). Returns false when the shop was not
## available (nothing changes then).
static func begin_shop_session() -> bool:
	if not shop_available():
		return false
	GameState.shop_session_done_today = true
	return true


## Debug (PRD cafe-and-popularity FR-11): today's session can be held again. Also makes the shop available when Pastry Time was skipped, so a designer can try any popularity.
static func reopen_shop() -> void:
	GameState.shop_open = true
	GameState.shop_session_done_today = false


## Applies one shop log [param entry] to GameState and appends it to [member GameState.shop_log]: its pastries
## ([member ShopCustomer.taken] of [member ShopCustomer.taken_id]) leave the stock, its Obols are added and its
## popularity delta goes through [Popularity] ([member ShopCustomer.popularity_delta] is overwritten with the delta
## actually applied after clamping).
## Returns the entry.
static func record_shop_entry(entry: ShopCustomer) -> ShopCustomer:
	if entry == null:
		return null
	if entry.pastries_taken() > 0 and entry.jinxed:
		GameState.remove_jinxed_good(entry.taken_id, mini(entry.pastries_taken(),
				GameState.get_jinxed_count(entry.taken_id)))
	elif entry.pastries_taken() > 0:
		GameState.remove_crafted_good(entry.taken_id, mini(entry.pastries_taken(),
				GameState.get_crafted_count(entry.taken_id)))
	GameState.add_obols(entry.obols)
	entry.popularity_delta = Popularity.change(entry.popularity_delta)
	GameState.shop_log.append(entry)
	return entry


## Go to sleep: sends every pastry left to the compost, stores the
## day's summary (the whole shop log) in GameState.last_day_summary, advances the day and starts the next one.
## Returns the summary.
static func sleep() -> DaySummary:
	var summary := DaySummary.new()
	summary.day = GameState.day
	summary.shop_opened = GameState.shop_session_done_today
	summary.customers = GameState.shop_log.duplicate()
	for entry: ShopCustomer in summary.customers:
		summary.obols_earned += entry.total_obols()
	summary.popularity_after = GameState.popularity
	summary.leftovers = GameState.compost_all_crafted_goods()
	GameState.last_day_summary = summary
	GameState.pending_shift = null
	GameState.day += 1
	_grow_garden(summary)
	start_day()
	return summary


## The garden's morning harvest (Open Garden upgrade): compost used, ingredients added, both on [param summary].
static func _grow_garden(summary: DaySummary) -> void:
	if not BakeryModifiers.current().garden:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, "garden"])
	var harvest: Dictionary = Garden.harvest(GameState.compost, Garden.config(), rng)
	summary.garden_used = harvest["used"]
	summary.garden_gained = harvest["gained"]
	if not summary.garden_used.is_empty():
		GameState.remove_compost(summary.garden_used)
	if not summary.garden_gained.is_empty():
		GameState.add_ingredients(summary.garden_gained)
