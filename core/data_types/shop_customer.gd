class_name ShopCustomer
extends RefCounted
## One entry of today's shop log (PRD bakery-day-loop FR-7, PRD cafe-and-popularity FR-13..FR-21, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): a cafe guest's bubble served or failed. Entries are recorded as they happen through [method DayCycle.record_shop_entry] into
## [member GameState.shop_log]; [DaySummary] reads them on waking.

## GUEST: one bubble of a seated cafe guest. COUNTER: one pastry the familiar sold at the counter (normal price, no
## popularity). HAPPY_BONUS: legacy, the removed happy customers bonus; nothing makes it
## any more, it stays so a save written before its removal still loads (only [member obols] and
## [member popularity_delta] matter).
enum Kind { GUEST, HAPPY_BONUS, COUNTER }

var kind: Kind = Kind.GUEST
var customer_name: String = ""
var customer_color: Color = Color.WHITE
## Guest: the recipe (or, when [member drink], the drink id) the bubble asked for.
var recipe_id: StringName = &""
## Guest: true for a drink bubble (PRD cafe-and-popularity FR-29): [member recipe_id] is a [DrinkData] id.
var drink: bool = false
## Guest: 1.
var quantity: int = 0
## Obols paid; 0 when failed.
var obols: int = 0
var success: bool = false
## Popularity this entry changed (after clamping, once recorded). PRD cafe-and-popularity FR-4.
var popularity_delta: int = 0
## The pastry (recipe id) this entry takes out of GameState's stock, &"" when none ([member recipe_id] for a
## pastry handed over).
var taken_id: StringName = &""
## How many of [member taken_id] leave the stock (1 for a pastry handed to a guest).
var taken: int = 0
## True when the pastry taken was a jinxed one (it leaves [member GameState.jinxed_goods]); with [member success] the
## guest loved it, without it the guest hated it (PRD pastry-time-timing-bar).
var jinxed: bool = false


## Pastries this entry takes from stock.
func pastries_taken() -> int:
	return taken if taken_id != &"" else 0


## Obols this entry pays in all.
func total_obols() -> int:
	return obols


## Plain-data form for the save file (SaveFile): every id and key is a String.
func to_dict() -> Dictionary:
	return {
		"kind": int(kind), "customer": customer_name, "color": customer_color.to_html(true),
		"recipe_id": String(recipe_id), "drink": drink, "quantity": quantity, "obols": obols,
		"success": success,
		"popularity_delta": popularity_delta, "taken_id": String(taken_id), "taken": taken, "jinxed": jinxed,
	}


## Rebuilds an entry from [method to_dict] output (ints may be floats after JSON); null when a field is missing or
## has the wrong type, or the kind is unknown.
static func from_dict(data: Dictionary) -> ShopCustomer:
	var entry := ShopCustomer.new()
	var kind_value: Variant = data.get("kind")
	if not _is_number(kind_value) or int(kind_value) < 0 or int(kind_value) >= Kind.size():
		return null
	entry.kind = int(kind_value) as Kind
	for key: String in ["customer", "color", "recipe_id", "taken_id"]:
		if typeof(data.get(key)) != TYPE_STRING:
			return null
	if not String(data["color"]).is_valid_html_color():
		return null
	for key: String in ["drink", "success"]:
		if typeof(data.get(key)) != TYPE_BOOL:
			return null
	for key: String in ["quantity", "obols", "popularity_delta", "taken"]:
		if not _is_number(data.get(key)):
			return null
	entry.customer_name = data["customer"]
	entry.customer_color = Color.html(data["color"])
	entry.recipe_id = RenamedIds.current(StringName(data["recipe_id"]))
	entry.drink = data["drink"]
	entry.quantity = int(data["quantity"])
	entry.obols = int(data["obols"])
	entry.success = data["success"]
	entry.popularity_delta = int(data["popularity_delta"])
	entry.taken_id = RenamedIds.current(StringName(data["taken_id"]))
	entry.taken = int(data["taken"])
	# Older saves have no "jinxed" key: not jinxed.
	var jinxed_value: Variant = data.get("jinxed", false)
	if typeof(jinxed_value) != TYPE_BOOL:
		return null
	entry.jinxed = jinxed_value
	return entry


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
