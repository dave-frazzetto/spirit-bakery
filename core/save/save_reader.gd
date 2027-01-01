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


## id -> count, every id must be in [param known] (a Dictionary of id -> true) and every count >= 0. A renamed id counts
## under its new name ([RenamedIds]).
func counts(key: String, known: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var raw: Dictionary = dictionary(key)
	for raw_id: Variant in raw:
		var value: Variant = raw[raw_id]
		if typeof(raw_id) != TYPE_STRING or (typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT) \
				or int(value) < 0:
			fail("%s has a bad entry" % key)
			return {}
		var id: StringName = RenamedIds.current(StringName(raw_id))
		if not known.has(id):
			fail("%s: unknown id %s" % [key, raw_id])
			return {}
		out[id] = out.get(id, 0) + int(value)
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


## Saved card paths. A card that is gone or not a card fails (a hexed card that is gone loads as its plain card,
## [method CardRefs.plain_if_gone]); an inactive card ([method CardData.is_active]) is dropped
## quietly, so the list may come back shorter (ADR cards-have-an-active-switch).
func deck(key: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for raw: Variant in array(key):
		var path: Variant = CardRefs.plain_if_gone(raw) if typeof(raw) == TYPE_STRING else raw
		if typeof(path) != TYPE_STRING or not ResourceLoader.exists(path):
			fail("%s: card %s is gone" % [key, path])
			return []
		var card: CardData = load(path) as CardData
		if card == null:
			fail("%s: %s is not a card" % [key, path])
			return []
		if card.is_active():
			out.append(card)
	return out


## Owned upgrade ids; an inactive upgrade is dropped (like an inactive card), an unknown id refuses the save.
func upgrades(key: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for raw_id: Variant in array(key):
		var upgrade: BakeryUpgrade = null
		if typeof(raw_id) == TYPE_STRING:
			upgrade = BakeryModifiers.catalog().find(RenamedIds.current(StringName(raw_id)))
		if upgrade == null:
			fail("%s: unknown upgrade %s" % [key, raw_id])
			return []
		if upgrade.is_active():
			out.append(upgrade.id)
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
			if typeof(raw_star) != TYPE_STRING:
				fail("%s: bad star id %s" % [key, raw_star])
				return {}
			var star: StarData = chart.find_star(RenamedIds.current(StringName(raw_star)))
			if star == null:
				# A star taken off the chart: its ranks return to the unspent pool (the stars bought are kept).
				continue
			var rank: Variant = raw_ranks[raw_star]
			if not is_whole_number(rank) or int(rank) < 1 or int(rank) > star.max_rank:
				fail("%s: bad rank for star %s" % [key, raw_star])
				return {}
			ranks[star.id] = int(rank)
		out[StringName(raw_familiar)] = ranks
	return out


func shop_log(key: String, recipes: Dictionary) -> Array[ShopCustomer]:
	var out: Array[ShopCustomer] = []
	var drinks: DrinkMenu = DayCycle.drink_menu()
	for raw: Variant in array(key):
		var entry: ShopCustomer = ShopCustomer.from_dict(raw) if typeof(raw) == TYPE_DICTIONARY else null
		if entry == null:
			fail("%s has a bad entry" % key)
			return []
		if entry.kind != ShopCustomer.Kind.HAPPY_BONUS and entry.recipe_id != &"":
			var known: bool = drinks.find(entry.recipe_id) != null if entry.drink else recipes.has(entry.recipe_id)
			if not known:
				fail("%s: unknown item %s" % [key, entry.recipe_id])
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


## An array of card references (a resource path, or a merged card recipe: see [CardRefs]); every card must load. An
## inactive card (a cauldron card when either half is) is dropped quietly, so the list may come back shorter.
func cards(key: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for raw: Variant in array(key):
		var card: CardData = CardRefs.decode(raw)
		if card == null:
			fail("%s: a card is gone or malformed" % key)
			return []
		if card.is_active():
			out.append(card)
	return out
