class_name GameStateCodec
extends RefCounted
## Turns the GameState autoload into plain JSON-safe data and back (ADR
## strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save). Node-free: the state is a
## parameter, so GameState stays thin.
##
## [method decode] is two-phase: everything is validated and built into locals first; GameState is written only when
## nothing failed, so a failed load never leaves it half written. Ids are Strings in the file (also dictionary keys),
## ints come back as floats from JSON so every number goes through int().

const INGREDIENT_DIR := "res://data/ingredients"


## The flat state dictionary (the value of "state" in the save file).
static func encode(state: Node) -> Dictionary:
	var deck_paths: Array[String] = []
	for card: CardData in state.deck:
		if card == null or card.resource_path.is_empty():
			push_warning("GameStateCodec: a deck card without a resource path is not saved")
			continue
		deck_paths.append(card.resource_path)
	var orders: Array[Dictionary] = []
	for order: CustomerOrder in state.current_orders:
		orders.append({"recipe": String(order.recipe_id()), "quantity": order.quantity,
				"customer": order.customer_name, "color": order.customer_color.to_html(true)})
	var log_entries: Array[Dictionary] = []
	for entry: ShopCustomer in state.shop_log:
		if entry != null:
			log_entries.append(entry.to_dict())
	var stars: Dictionary = {}
	for familiar_id: StringName in state.familiar_stars:
		var ids: Array[String] = []
		for star_id: StringName in state.familiar_stars[familiar_id]:
			ids.append(String(star_id))
		stars[String(familiar_id)] = ids
	var upgrades: Array[String] = []
	for id: StringName in state.bakery_upgrades:
		upgrades.append(String(id))
	var flags: Dictionary = {}
	for flag: StringName in state.story_flags:
		flags[String(flag)] = state.story_flags[flag]
	return {
		"day": state.day,
		"obols": state.obols,
		"popularity": state.popularity,
		"max_health": state.max_health,
		"world_seed": state.world_seed,
		"ingredients": _counts_out(state.ingredients),
		"crafted_goods": _counts_out(state.crafted_goods),
		"compost": _counts_out(state.compost),
		"deck": deck_paths,
		"familiars": _counts_out(state.familiars),
		"familiar_stars": stars,
		"bakery_upgrades": upgrades,
		"story_flags": flags,
		"shift_locked": state.shift_locked,
		"door_used_today": state.door_used_today,
		"shop_open": state.shop_open,
		"shop_session_done_today": state.shop_session_done_today,
		"orders_board_seen_today": state.orders_board_seen_today,
		"current_orders": orders,
		"shop_log": log_entries,
		"last_day_summary": state.last_day_summary.to_dict() if state.last_day_summary != null else null,
		"reroll": DayCycle.reroll(),
	}


## Validates [param data] and, only when it is whole, writes it into [param state]. Returns "" on success, else why
## the save cannot be used (state untouched).
static func decode(data: Dictionary, state: Node) -> String:
	var r := _Reader.new(data)
	var day: int = r.integer("day", 1)
	var obols: int = r.integer("obols", 0)
	var popularity: int = Popularity.clamp_value(r.integer("popularity", -1000000))
	var max_health: int = r.integer("max_health", 1)
	var world_seed: int = r.integer("world_seed", -2147483648)
	var reroll: int = r.integer("reroll", 0)
	var shift_locked: bool = r.boolean("shift_locked")
	var door_used: bool = r.boolean("door_used_today")
	var shop_open: bool = r.boolean("shop_open")
	var session_done: bool = r.boolean("shop_session_done_today")
	var board_seen: bool = r.boolean("orders_board_seen_today")
	if not r.error.is_empty():
		return r.error

	var recipe_ids: Dictionary = _recipe_ids()
	var ingredient_ids: Dictionary = _ingredient_ids()
	var ingredients: Dictionary[StringName, int] = r.counts("ingredients", ingredient_ids)
	var crafted: Dictionary[StringName, int] = r.counts("crafted_goods", recipe_ids)
	var all_ids: Dictionary = ingredient_ids.duplicate()
	all_ids.merge(recipe_ids)
	var compost: Dictionary[StringName, int] = r.counts("compost", all_ids)
	var familiars: Dictionary[StringName, int] = r.counts("familiars", _familiar_ids())
	var flags: Dictionary[StringName, bool] = r.flags("story_flags")
	var deck: Array[CardData] = r.deck("deck")
	var upgrades: Array[StringName] = r.upgrades("bakery_upgrades")
	var stars: Dictionary[StringName, Array] = r.stars("familiar_stars")
	var orders: Array[CustomerOrder] = r.orders("current_orders", recipe_ids)
	var log_entries: Array[ShopCustomer] = r.shop_log("shop_log", recipe_ids, orders.size())
	var summary: DaySummary = null
	if r.error.is_empty():
		var raw_summary: Variant = data.get("last_day_summary", "missing")
		if raw_summary is Dictionary:
			summary = DaySummary.from_dict(raw_summary)
			if summary == null:
				r.error = "last_day_summary is malformed"
		elif raw_summary != null:
			r.error = "last_day_summary is missing"
	if not r.error.is_empty():
		return r.error

	# Phase 2: nothing failed, write everything.
	var familiars_before: Array[StringName] = []
	familiars_before.assign(state.familiar_stars.keys())
	var popularity_before: int = state.popularity
	state.day = day
	state.obols = obols
	state.popularity = popularity
	state.max_health = max_health
	state.world_seed = world_seed
	state.ingredients = ingredients
	state.crafted_goods = crafted
	state.compost = compost
	state.deck = deck
	state.familiars = familiars
	state.familiar_stars = stars
	state.bakery_upgrades = upgrades
	state.story_flags = flags
	state.current_orders = orders
	state.shop_log = log_entries
	state.last_day_summary = summary
	state.shift_locked = shift_locked
	state.door_used_today = door_used
	state.shop_open = shop_open
	state.shop_session_done_today = session_done
	state.orders_board_seen_today = board_seen
	state.pending_shift = null
	state.last_shift_result = null
	DayCycle.set_reroll(reroll)
	if popularity != popularity_before:
		EventBus.popularity_changed.emit(popularity, popularity - popularity_before)
	EventBus.ingredients_changed.emit()
	EventBus.crafted_goods_changed.emit()
	EventBus.compost_changed.emit()
	EventBus.deck_changed.emit()
	EventBus.bakery_upgrades_changed.emit()
	var touched: Dictionary = {}
	for id: StringName in familiars_before:
		touched[id] = true
	for id: StringName in stars:
		touched[id] = true
	for id: StringName in touched:
		EventBus.familiar_stars_changed.emit(id)
	return ""


static func _counts_out(counts: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in counts:
		out[String(id)] = counts[id]
	return out


## Recipe ids of the recipe book (id -> true).
static func _recipe_ids() -> Dictionary:
	var out: Dictionary = {}
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null:
			out[recipe.id] = true
	return out


## Ingredient ids of the recipe book plus every IngredientData in data/ingredients (id -> true).
static func _ingredient_ids() -> Dictionary:
	var out: Dictionary = {}
	for ingredient: IngredientData in DayCycle.book().ingredients:
		if ingredient != null:
			out[ingredient.id] = true
	for file: String in DirAccess.get_files_at(INGREDIENT_DIR):
		var name: String = file.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var ingredient: IngredientData = load("%s/%s" % [INGREDIENT_DIR, name]) as IngredientData
		if ingredient != null:
			out[ingredient.id] = true
	return out


static func _familiar_ids() -> Dictionary:
	var out: Dictionary = {}
	for familiar: FamiliarData in FamiliarModifiers.roster().familiars:
		if familiar != null:
			out[familiar.id] = true
	return out


## Validation helpers over the raw dictionary; the first failure is kept in [member error], later reads return
## harmless defaults.
class _Reader extends RefCounted:
	var data: Dictionary
	var error: String = ""

	func _init(p_data: Dictionary) -> void:
		data = p_data

	func fail(reason: String) -> void:
		if error.is_empty():
			error = reason

	func integer(key: String, minimum: int) -> int:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			fail("%s is missing or not a number" % key)
			return 0
		if int(value) < minimum:
			fail("%s is out of range" % key)
			return 0
		return int(value)

	func boolean(key: String) -> bool:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_BOOL:
			fail("%s is missing or not a bool" % key)
			return false
		return value

	func dictionary(key: String) -> Dictionary:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_DICTIONARY:
			fail("%s is missing or not a dictionary" % key)
			return {}
		return value

	func array(key: String) -> Array:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_ARRAY:
			fail("%s is missing or not an array" % key)
			return []
		return value

	## id -> count, every id must be in [param known] (a Dictionary of id -> true) and every count >= 0.
	func counts(key: String, known: Dictionary) -> Dictionary[StringName, int]:
		var out: Dictionary[StringName, int] = {}
		var raw: Dictionary = dictionary(key)
		for raw_id: Variant in raw:
			var value: Variant = raw[raw_id]
			if typeof(raw_id) != TYPE_STRING or (typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT) \
					or int(value) < 0:
				fail("%s has a bad entry" % key)
				return {}
			var id := StringName(raw_id)
			if not known.has(id):
				fail("%s: unknown id %s" % [key, raw_id])
				return {}
			out[id] = int(value)
		return out

	func flags(key: String) -> Dictionary[StringName, bool]:
		var out: Dictionary[StringName, bool] = {}
		var raw: Dictionary = dictionary(key)
		for raw_id: Variant in raw:
			if typeof(raw_id) != TYPE_STRING or typeof(raw[raw_id]) != TYPE_BOOL:
				fail("%s has a bad entry" % key)
				return {}
			out[StringName(raw_id)] = raw[raw_id]
		return out

	func deck(key: String) -> Array[CardData]:
		var out: Array[CardData] = []
		for path: Variant in array(key):
			if typeof(path) != TYPE_STRING or not ResourceLoader.exists(path):
				fail("%s: card %s is gone" % [key, path])
				return []
			var card: CardData = load(path) as CardData
			if card == null:
				fail("%s: %s is not a card" % [key, path])
				return []
			out.append(card)
		return out

	func upgrades(key: String) -> Array[StringName]:
		var out: Array[StringName] = []
		for raw_id: Variant in array(key):
			if typeof(raw_id) != TYPE_STRING or BakeryModifiers.catalog().find(StringName(raw_id)) == null:
				fail("%s: unknown upgrade %s" % [key, raw_id])
				return []
			out.append(StringName(raw_id))
		return out

	func stars(key: String) -> Dictionary[StringName, Array]:
		var out: Dictionary[StringName, Array] = {}
		var raw: Dictionary = dictionary(key)
		for raw_familiar: Variant in raw:
			var chart: StarChartData = null
			if typeof(raw_familiar) == TYPE_STRING:
				chart = StarChart.chart_of(StringName(raw_familiar))
			if chart == null or typeof(raw[raw_familiar]) != TYPE_ARRAY:
				fail("%s: unknown familiar %s" % [key, raw_familiar])
				return {}
			var ids: Array = []
			for raw_star: Variant in raw[raw_familiar]:
				if typeof(raw_star) != TYPE_STRING or chart.find_star(StringName(raw_star)) == null:
					fail("%s: unknown star %s" % [key, raw_star])
					return {}
				ids.append(StringName(raw_star))
			out[StringName(raw_familiar)] = ids
		return out

	func orders(key: String, recipes: Dictionary) -> Array[CustomerOrder]:
		var out: Array[CustomerOrder] = []
		var by_id: Dictionary = {}
		for recipe: RecipeData in DayCycle.book().recipes:
			if recipe != null:
				by_id[recipe.id] = recipe
		for raw: Variant in array(key):
			if typeof(raw) != TYPE_DICTIONARY:
				fail("%s has a bad entry" % key)
				return []
			var recipe_id: Variant = raw.get("recipe")
			var quantity: Variant = raw.get("quantity")
			var customer: Variant = raw.get("customer")
			var color: Variant = raw.get("color")
			if typeof(recipe_id) != TYPE_STRING or not by_id.has(StringName(recipe_id)) \
					or (typeof(quantity) != TYPE_INT and typeof(quantity) != TYPE_FLOAT) or int(quantity) < 0 \
					or typeof(customer) != TYPE_STRING or typeof(color) != TYPE_STRING \
					or not String(color).is_valid_html_color():
				fail("%s has a bad entry" % key)
				return []
			out.append(CustomerOrder.new(by_id[StringName(recipe_id)], int(quantity), customer, Color.html(color)))
		return out

	func shop_log(key: String, recipes: Dictionary, order_count: int) -> Array[ShopCustomer]:
		var out: Array[ShopCustomer] = []
		var drinks: DrinkMenu = DayCycle.drink_menu()
		for raw: Variant in array(key):
			var entry: ShopCustomer = ShopCustomer.from_dict(raw) if typeof(raw) == TYPE_DICTIONARY else null
			if entry == null:
				fail("%s has a bad entry" % key)
				return []
			if entry.kind == ShopCustomer.Kind.ORDER and (entry.order_index < 0 or entry.order_index >= order_count):
				fail("%s: order index out of range" % key)
				return []
			if entry.kind == ShopCustomer.Kind.GUEST and entry.recipe_id != &"":
				var known: bool = drinks.find(entry.recipe_id) != null if entry.drink else recipes.has(entry.recipe_id)
				if not known:
					fail("%s: unknown item %s" % [key, entry.recipe_id])
					return []
			elif entry.kind == ShopCustomer.Kind.ORDER and not recipes.has(entry.recipe_id):
				fail("%s: unknown recipe %s" % [key, entry.recipe_id])
				return []
			if entry.taken_id != &"" and not recipes.has(entry.taken_id):
				fail("%s: unknown pastry %s" % [key, entry.taken_id])
				return []
			out.append(entry)
		return out
