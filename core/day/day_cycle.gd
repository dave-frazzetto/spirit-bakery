class_name DayCycle
extends RefCounted
## The bakery's day (PRD bakery-day-loop FR-1..FR-3, FR-7, ADR day-cycle-rules-in-core-day, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): today's orders, the shop's availability, the shop log
## and Go to sleep, as static functions over the GameState autoload.
##
## Nothing is resolved in advance: once Pastry Time is done ([method open_shop]) the witch may open the shop once
## ([method begin_shop_session]); the shop front runs a live [CafeSession] and records what happens through
## [method record_shop_entry] into [member GameState.shop_log]. [method sleep] fills every order not collected from
## stock. Every order moves the shop's popularity ([Popularity], PRD cafe-and-popularity FR-4, FR-5): + win when
## filled, - fail when failed. Callers of [method sleep] then go to the bakery (`SceneRouter.goto(&"bakery")`).

const RECIPE_BOOK_PATH := "res://data/recipe_book.tres"
const ORDERS_CONFIG_PATH := "res://data/bakery/orders_config.tres"
const BAKERY_SETTINGS_PATH := "res://data/bakery/bakery_settings.tres"
const DRINK_MENU_PATH := "res://data/drinks/drink_menu.tres"

## Tests inject in-memory data here; null reads the designer files above.
static var book_override: RecipeBook = null
static var orders_config_override: OrdersConfig = null
static var bakery_settings_override: BakerySettings = null
static var drink_menu_override: DrinkMenu = null

## Bumped by [method regenerate_orders] so each regeneration draws new orders.
static var _reroll: int = 0


## The regeneration counter, saved with the game so [method regenerate_orders] stays deterministic after a load.
static func reroll() -> int:
	return _reroll


static func set_reroll(value: int) -> void:
	_reroll = maxi(value, 0)


static func book() -> RecipeBook:
	if book_override != null:
		return book_override
	return load(RECIPE_BOOK_PATH) as RecipeBook if ResourceLoader.exists(RECIPE_BOOK_PATH) else RecipeBook.new()


static func orders_config() -> OrdersConfig:
	if orders_config_override != null:
		return orders_config_override
	return load(ORDERS_CONFIG_PATH) as OrdersConfig if ResourceLoader.exists(ORDERS_CONFIG_PATH) else OrdersConfig.new()


## The cafe, popularity and espresso tunables (ADR bakerysettings-replaces-shopconfig).
static func bakery_settings() -> BakerySettings:
	if bakery_settings_override != null:
		return bakery_settings_override
	if ResourceLoader.exists(BAKERY_SETTINGS_PATH):
		return load(BAKERY_SETTINGS_PATH) as BakerySettings
	return BakerySettings.new()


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
	orders_config_override = null
	bakery_settings_override = null
	drink_menu_override = null


## A new morning: today's orders (seeded from the world seed and the day), door and table unlocked, shop closed and
## its session not held yet, an empty shop log.
static func start_day() -> void:
	_reroll = 0
	GameState.current_orders = _generate_orders(hash([GameState.world_seed, GameState.day]))
	GameState.door_used_today = false
	GameState.shift_locked = false
	GameState.shop_open = false
	GameState.shop_session_done_today = false
	GameState.shop_log = [] as Array[ShopCustomer]
	GameState.orders_board_seen_today = false


## Debug: today's orders drawn again with a fresh seed.
static func regenerate_orders() -> void:
	_reroll += 1
	GameState.current_orders = _generate_orders(hash([GameState.world_seed, GameState.day, _reroll]))


## Today's Pastry Time is done: the shop may hold today's session (PRD cafe-and-popularity FR-12). Called when the
## night shift result is applied; no customer is resolved here.
static func open_shop() -> void:
	GameState.shop_open = true


## True when the witch can open the shop at its sign today: Pastry Time is done and today's session has not been
## held yet (PRD cafe-and-popularity FR-12).
static func shop_available() -> bool:
	return GameState.shop_open and not GameState.shop_session_done_today


## Marks today's session as held (called when the witch opens the shop, whatever happens next: a session is never
## resumed, ADR live-cafe-session-replaces-the-pre-resolved-shop-opening). Returns false when the shop was not
## available (nothing changes then).
static func begin_shop_session() -> bool:
	if not shop_available():
		return false
	GameState.shop_session_done_today = true
	return true


## Debug (PRD cafe-and-popularity FR-11): today's session can be held again (orders already collected stay
## collected). Also makes the shop available when Pastry Time was skipped, so a designer can try any popularity.
static func reopen_shop() -> void:
	GameState.shop_open = true
	GameState.shop_session_done_today = false


## True when today's order [param index] was already collected (filled or failed) by its spirit or at sleep.
static func is_order_collected(index: int) -> bool:
	return order_entry(index) != null


## The shop log entry of today's order [param index], or null while it is not collected.
static func order_entry(index: int) -> ShopCustomer:
	for entry: ShopCustomer in GameState.shop_log:
		if entry != null and entry.kind == ShopCustomer.Kind.ORDER and entry.order_index == index:
			return entry
	return null


## Today's orders with every collected one replaced by null (indices kept), the shape [ShopOpening] and
## [CafeSession] take.
static func uncollected_orders() -> Array[CustomerOrder]:
	var out: Array[CustomerOrder] = []
	for i: int in GameState.current_orders.size():
		out.append(null if is_order_collected(i) else GameState.current_orders[i])
	return out


## Indices of today's orders already collected, in board order.
static func collected_order_indices() -> Array[int]:
	var out: Array[int] = []
	for i: int in GameState.current_orders.size():
		if is_order_collected(i):
			out.append(i)
	return out


## Applies one shop log [param entry] to GameState and appends it to [member GameState.shop_log]: its pastries
## ([member ShopCustomer.taken] of [member ShopCustomer.taken_id]) leave the stock, its Obols are added and its
## popularity delta goes through [Popularity] ([member ShopCustomer.popularity_delta] is overwritten with the delta
## actually applied after clamping). An ORDER entry for an order already collected is ignored (returns null).
## Returns the entry.
static func record_shop_entry(entry: ShopCustomer) -> ShopCustomer:
	if entry == null:
		return null
	if entry.kind == ShopCustomer.Kind.ORDER and is_order_collected(entry.order_index):
		return null
	if entry.pastries_taken() > 0:
		GameState.remove_crafted_good(entry.taken_id, mini(entry.pastries_taken(),
				GameState.get_crafted_count(entry.taken_id)))
	GameState.add_obols(entry.obols)
	entry.popularity_delta = Popularity.change(entry.popularity_delta)
	GameState.shop_log.append(entry)
	return entry


## Go to sleep: fills every order not collected yet from stock (board order, all or nothing: filled ones pay and raise
## popularity, the others lower it; PRD cafe-and-popularity FR-5), sends every pastry left to the compost, stores the
## day's summary (the whole shop log) in GameState.last_day_summary, advances the day and starts the next one.
## Returns the summary.
static func sleep() -> DaySummary:
	var summary := DaySummary.new()
	summary.day = GameState.day
	summary.shop_opened = GameState.shop_session_done_today
	for entry: ShopCustomer in ShopOpening.resolve(uncollected_orders(), GameState.crafted_goods.duplicate()):
		entry.popularity_delta = Popularity.win_amount() if entry.success else -Popularity.fail_amount()
		record_shop_entry(entry)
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


## How many of today's orders [param stock] (recipe id -> pastries) would fill: the planning hint.
static func orders_filled_by(stock: Dictionary[StringName, int]) -> int:
	return ShopOpening.orders_filled(GameState.current_orders, stock)


## Pastries left once the orders not collected yet take theirs from today's stock (what Go to sleep would compost).
static func stock_after_uncollected_orders() -> Dictionary[StringName, int]:
	var stock: Dictionary[StringName, int] = GameState.crafted_goods.duplicate()
	return ShopOpening.remaining_stock(stock, ShopOpening.resolve(uncollected_orders(), stock))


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


static func _generate_orders(seed_value: int) -> Array[CustomerOrder]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return OrderGenerator.generate(book(), orders_config(), rng)
