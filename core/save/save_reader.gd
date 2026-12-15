class_name SaveReader
extends RefCounted
## Validation helpers over a raw saved dictionary (what JSON parsed): the first failure is kept in [member error],
## later reads return harmless defaults, so a decoder reads everything and checks [member error] once. Shared by
## [GameStateCodec] and the dungeon's [RunSave].
##
## JSON numbers are doubles and keys are Strings: whole numbers are accepted as float or int, ids come back as
## StringNames only through the typed readers below.

## Whole floats are exact up to this magnitude.
const MAX_EXACT := 9007199254740992.0

var data: Dictionary
var error: String = ""


func _init(p_data: Dictionary) -> void:
	data = p_data


func fail(reason: String) -> void:
	if error.is_empty():
		error = reason


func integer(key: String, minimum: int) -> int:
	var value: Variant = data.get(key)
	if not is_whole_number(value):
		fail("%s is missing or not a whole number" % key)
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


## Star ranks: familiar id -> {star id -> rank 1..max_rank}.
func stars(key: String) -> Dictionary[StringName, Dictionary]:
	var out: Dictionary[StringName, Dictionary] = {}
	var raw: Dictionary = dictionary(key)
	for raw_familiar: Variant in raw:
		var chart: StarChartData = null
		if typeof(raw_familiar) == TYPE_STRING:
			chart = StarChart.chart_of(StringName(raw_familiar))
		if chart == null or typeof(raw[raw_familiar]) != TYPE_DICTIONARY:
			fail("%s: unknown familiar %s" % [key, raw_familiar])
			return {}
		var ranks: Dictionary = {}
		var raw_ranks: Dictionary = raw[raw_familiar]
		for raw_star: Variant in raw_ranks:
			var star: StarData = chart.find_star(StringName(raw_star)) if typeof(raw_star) == TYPE_STRING else null
			if star == null:
				fail("%s: unknown star %s" % [key, raw_star])
				return {}
			var rank: Variant = raw_ranks[raw_star]
			if not is_whole_number(rank) or int(rank) < 1 or int(rank) > star.max_rank:
				fail("%s: bad rank for star %s" % [key, raw_star])
				return {}
			ranks[StringName(raw_star)] = int(rank)
		out[StringName(raw_familiar)] = ranks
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


## True for an int, or a float with no fraction that a double holds exactly (JSON gives every number as a float).
static func is_whole_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var number: float = value
	return is_finite(number) and absf(number) < MAX_EXACT and is_equal_approx(number, roundf(number))


## A String field (any content).
func text(key: String) -> String:
	var value: Variant = data.get(key)
	if typeof(value) != TYPE_STRING:
		fail("%s is missing or not text" % key)
		return ""
	return value


## An int stored as a String (exact beyond a double's 53 bits: the rng seed and state). Fails unless the text is the
## canonical form of a 64-bit int.
func big_int(key: String) -> int:
	var raw: String = text(key)
	if not error.is_empty():
		return 0
	if not raw.is_valid_int() or not _fits_int64(raw):
		fail("%s is not a whole number" % key)
		return 0
	var number: int = raw.to_int()
	if str(number) != raw:
		fail("%s is not a whole number" % key)
		return 0
	return number


## Whether the digits of [param raw] (an integer text) fit a signed 64-bit int, checked without parsing.
static func _fits_int64(raw: String) -> bool:
	var negative: bool = raw.begins_with("-")
	var digits: String = raw.trim_prefix("-").trim_prefix("+")
	if digits.length() < 19:
		return true
	return digits.length() == 19 and digits <= ("9223372036854775808" if negative else "9223372036854775807")


## An array of Strings as StringNames.
func ids(key: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for raw_id: Variant in array(key):
		if typeof(raw_id) != TYPE_STRING:
			fail("%s has a bad entry" % key)
			return []
		out.append(StringName(raw_id))
	return out


## An array of Strings.
func strings(key: String) -> Array[String]:
	var out: Array[String] = []
	for raw_id: Variant in array(key):
		if typeof(raw_id) != TYPE_STRING:
			fail("%s has a bad entry" % key)
			return []
		out.append(raw_id)
	return out


## An array of card references (a resource path, or a merged card recipe: see [CardRefs]); every card must load.
func cards(key: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for raw: Variant in array(key):
		var card: CardData = CardRefs.decode(raw)
		if card == null:
			fail("%s: a card is gone or malformed" % key)
			return []
		out.append(card)
	return out
