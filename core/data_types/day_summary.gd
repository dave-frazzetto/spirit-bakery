class_name DaySummary
extends RefCounted
## What happened at the shop during a day, shown on waking (PRD bakery-day-loop FR-3, PRD cafe-and-popularity FR-5).
## Built by DayCycle.sleep() from the day's shop log.

var day: int = 0
## True when the shop session ran that day (the witch opened the shop at its sign).
var shop_opened: bool = false
## The day's shop log, in order: orders collected or failed (in the session or filled at sleep), cafe guests' bubbles
## served or failed and the happy customers bonus.
var customers: Array[ShopCustomer] = []
## Recipe id -> pastries sent to compost.
var leftovers: Dictionary[StringName, int] = {}
## Every Obol earned.
var obols_earned: int = 0
## Popularity when the day ended (PRD cafe-and-popularity FR-4, FR-5).
var popularity_after: int = 0
## Ingredient id -> amount the garden grew this morning (empty without the garden).
var garden_gained: Dictionary[StringName, int] = {}
## Compost id -> amount the garden used for it.
var garden_used: Dictionary[StringName, int] = {}


func orders_filled() -> int:
	return _count(ShopCustomer.Kind.ORDER, true)


func orders_failed() -> int:
	return _count(ShopCustomer.Kind.ORDER, false)


## Cafe guests' bubbles served.
func guests_served() -> int:
	return _count(ShopCustomer.Kind.GUEST, true)


## Cafe guests' bubbles failed (expired or a wrong pastry).
func guests_failed() -> int:
	return _count(ShopCustomer.Kind.GUEST, false)


## Obols of the happy customers bonus (0 when none).
func happy_bonus_obols() -> int:
	var n: int = 0
	for c: ShopCustomer in customers:
		if c != null and c.kind == ShopCustomer.Kind.HAPPY_BONUS:
			n += c.obols
	return n


## Popularity gained (or lost, negative) over the day's entries.
func popularity_change() -> int:
	var n: int = 0
	for c: ShopCustomer in customers:
		if c != null:
			n += c.popularity_delta
	return n


func _count(kind: ShopCustomer.Kind, success: bool) -> int:
	var n: int = 0
	for c: ShopCustomer in customers:
		if c != null and c.kind == kind and c.success == success:
			n += 1
	return n


## Plain-data form for the save file (SaveFile).
func to_dict() -> Dictionary:
	var entries: Array[Dictionary] = []
	for c: ShopCustomer in customers:
		if c != null:
			entries.append(c.to_dict())
	return {
		"day": day, "shop_opened": shop_opened, "customers": entries,
		"leftovers": _counts_to_dict(leftovers), "obols_earned": obols_earned,
		"popularity_after": popularity_after, "garden_gained": _counts_to_dict(garden_gained),
		"garden_used": _counts_to_dict(garden_used),
	}


## Rebuilds a summary from [method to_dict] output; null when a field is missing or malformed.
static func from_dict(data: Dictionary) -> DaySummary:
	var summary := DaySummary.new()
	for key: String in ["day", "obols_earned", "popularity_after"]:
		if not ShopCustomer._is_number(data.get(key)):
			return null
	if typeof(data.get("shop_opened")) != TYPE_BOOL or typeof(data.get("customers")) != TYPE_ARRAY:
		return null
	summary.day = int(data["day"])
	summary.shop_opened = data["shop_opened"]
	summary.obols_earned = int(data["obols_earned"])
	summary.popularity_after = int(data["popularity_after"])
	for raw: Variant in data["customers"]:
		if typeof(raw) != TYPE_DICTIONARY:
			return null
		var entry: ShopCustomer = ShopCustomer.from_dict(raw)
		if entry == null:
			return null
		summary.customers.append(entry)
	var leftovers_in: Variant = _counts_from_dict(data.get("leftovers"))
	var gained_in: Variant = _counts_from_dict(data.get("garden_gained"))
	var used_in: Variant = _counts_from_dict(data.get("garden_used"))
	if leftovers_in == null or gained_in == null or used_in == null:
		return null
	summary.leftovers = leftovers_in
	summary.garden_gained = gained_in
	summary.garden_used = used_in
	return summary


static func _counts_to_dict(counts: Dictionary[StringName, int]) -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in counts:
		out[String(id)] = counts[id]
	return out


## id -> count from a JSON dictionary; null when it is not a dictionary of numbers.
static func _counts_from_dict(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var out: Dictionary[StringName, int] = {}
	for key: Variant in raw:
		if typeof(key) != TYPE_STRING or not ShopCustomer._is_number(raw[key]):
			return null
		out[StringName(key)] = int(raw[key])
	return out
