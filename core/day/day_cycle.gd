class_name DayCycle
extends RefCounted
## The bakery's day (PRD bakery-day-loop FR-1..FR-3, FR-7, ADR day-cycle-rules-in-core-day): today's orders, the
## shop opening and Go to sleep, as static functions over the GameState autoload.
##
## The opening is computed once, when the night shift result is applied ([method open_shop]), into an ordered list
## of [ShopCustomer] events with a cursor in GameState. The shop front applies them one by one as they play
## ([method apply_next_customer]); [method sleep] applies whatever is left, so watching and skipping always agree.
## Callers of [method sleep] then go to the bakery (`SceneRouter.goto(&"bakery")`).

const RECIPE_BOOK_PATH := "res://data/recipe_book.tres"
const ORDERS_CONFIG_PATH := "res://data/bakery/orders_config.tres"
const SHOP_CONFIG_PATH := "res://data/bakery/shop_config.tres"

## Tests inject in-memory data here; null reads the designer files above.
static var book_override: RecipeBook = null
static var orders_config_override: OrdersConfig = null
static var shop_config_override: ShopConfig = null

## Bumped by [method regenerate_orders] so each regeneration draws new orders.
static var _reroll: int = 0


static func book() -> RecipeBook:
	if book_override != null:
		return book_override
	return load(RECIPE_BOOK_PATH) as RecipeBook if ResourceLoader.exists(RECIPE_BOOK_PATH) else RecipeBook.new()


static func orders_config() -> OrdersConfig:
	if orders_config_override != null:
		return orders_config_override
	return load(ORDERS_CONFIG_PATH) as OrdersConfig if ResourceLoader.exists(ORDERS_CONFIG_PATH) else OrdersConfig.new()


static func shop_config() -> ShopConfig:
	if shop_config_override != null:
		return shop_config_override
	return load(SHOP_CONFIG_PATH) as ShopConfig if ResourceLoader.exists(SHOP_CONFIG_PATH) else ShopConfig.new()


## Clears the test overrides.
static func reset_overrides() -> void:
	book_override = null
	orders_config_override = null
	shop_config_override = null


## A new morning: today's orders (seeded from the world seed and the day), door and table unlocked, shop closed.
static func start_day() -> void:
	_reroll = 0
	GameState.current_orders = _generate_orders(hash([GameState.world_seed, GameState.day]))
	GameState.door_used_today = false
	GameState.shift_locked = false
	GameState.shop_open = false
	GameState.shop_customers = [] as Array[ShopCustomer]
	GameState.shop_cursor = 0
	GameState.orders_board_seen_today = false


## Debug: today's orders drawn again with a fresh seed.
static func regenerate_orders() -> void:
	_reroll += 1
	GameState.current_orders = _generate_orders(hash([GameState.world_seed, GameState.day, _reroll]))


## Opens the shop on today's stock: the whole opening is resolved now and played later. Called once when the
## night shift result is applied; does nothing if the shop is already open.
static func open_shop() -> void:
	if GameState.shop_open:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, "shop"])
	var shop: ShopConfig = shop_config()
	var orders_cfg: OrdersConfig = orders_config()
	var mods: BakeryModifiers = BakeryModifiers.current()
	GameState.shop_customers = ShopOpening.resolve(GameState.current_orders, GameState.crafted_goods.duplicate(),
			shop.walk_in_customers + mods.extra_walk_ins, book(), rng, orders_cfg.customer_names,
			orders_cfg.customer_colors, mods.drink_income)
	GameState.shop_cursor = 0
	GameState.shop_open = true


## Customers of the opening not applied yet.
static func customers_left() -> int:
	return maxi(GameState.shop_customers.size() - GameState.shop_cursor, 0) if GameState.shop_open else 0


## Applies the next customer of the opening (pastries out, Obols in) and returns it; null when none is left. A
## successful event whose pastries are no longer in stock (removed since the opening) fails instead.
static func apply_next_customer() -> ShopCustomer:
	if not GameState.shop_open or GameState.shop_cursor >= GameState.shop_customers.size():
		return null
	var event: ShopCustomer = GameState.shop_customers[GameState.shop_cursor]
	GameState.shop_cursor += 1
	if event.success:
		if GameState.remove_crafted_good(event.recipe_id, event.quantity):
			GameState.add_obols(event.obols)
		else:
			event.missing = maxi(event.quantity - GameState.get_crafted_count(event.recipe_id), 0)
			event.success = false
			event.obols = 0
	GameState.add_obols(event.drink_obols)
	return event


## Go to sleep: settles the remaining customers, sends every pastry left to the compost, stores the day's summary
## in GameState.last_day_summary, advances the day and starts the next one. Returns the summary.
static func sleep() -> DaySummary:
	var summary := DaySummary.new()
	summary.day = GameState.day
	summary.shop_opened = GameState.shop_open
	if GameState.shop_open:
		while apply_next_customer() != null:
			pass
		summary.customers = GameState.shop_customers.duplicate()
	else:
		for i: int in GameState.current_orders.size():
			var order: CustomerOrder = GameState.current_orders[i]
			var failed := ShopCustomer.new()
			failed.kind = ShopCustomer.Kind.ORDER
			failed.customer_name = order.customer_name
			failed.customer_color = order.customer_color
			failed.recipe_id = order.recipe_id()
			failed.quantity = order.quantity
			failed.order_index = i
			summary.customers.append(failed)
	for event: ShopCustomer in summary.customers:
		summary.obols_earned += event.total_obols()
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
