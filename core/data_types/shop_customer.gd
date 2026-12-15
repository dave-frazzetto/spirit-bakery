class_name ShopCustomer
extends RefCounted
## One entry of today's shop log (PRD bakery-day-loop FR-7, PRD cafe-and-popularity FR-13..FR-21, ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): an order collected or failed (by its spirit during the
## shop session, or filled from stock at Go to sleep), a cafe guest's bubble served or failed, or a session's happy
## customers bonus. Entries are recorded as they happen through [method DayCycle.record_shop_entry] into
## [member GameState.shop_log]; [DaySummary] reads them on waking.

## ORDER: a spirit's order. GUEST: one bubble of a seated cafe guest. HAPPY_BONUS: a session's happy customers bonus
## (not a customer: only [member obols] and [member popularity_delta] matter).
enum Kind { ORDER, GUEST, HAPPY_BONUS }

var kind: Kind = Kind.ORDER
var customer_name: String = ""
var customer_color: Color = Color.WHITE
## Order: the ordered recipe. Guest: the recipe (or, when [member drink], the drink id) the bubble asked for.
var recipe_id: StringName = &""
## Guest: true for a drink bubble (PRD cafe-and-popularity FR-29): [member recipe_id] is a [DrinkData] id.
var drink: bool = false
## Order: the ordered quantity (also shown when failed). Guest: 1.
var quantity: int = 0
## Obols paid; 0 when failed.
var obols: int = 0
var success: bool = false
## Failed order: how many pastries were missing (0 when successful or for guests).
var missing: int = 0
## Index into the day's orders, -1 for guests and the bonus.
var order_index: int = -1
## Popularity this entry changed (after clamping, once recorded). PRD cafe-and-popularity FR-4.
var popularity_delta: int = 0
## The pastry (recipe id) this entry takes out of GameState's stock, &"" when none. Usually [member recipe_id];
## a wrong delivery hands over the held pastry, not the one the bubble asked for.
var taken_id: StringName = &""
## How many of [member taken_id] leave the stock (an order's quantity when filled, 1 for a pastry handed to a guest).
var taken: int = 0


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
		"success": success, "missing": missing, "order_index": order_index,
		"popularity_delta": popularity_delta, "taken_id": String(taken_id), "taken": taken,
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
	for key: String in ["quantity", "obols", "missing", "order_index", "popularity_delta", "taken"]:
		if not _is_number(data.get(key)):
			return null
	entry.customer_name = data["customer"]
	entry.customer_color = Color.html(data["color"])
	entry.recipe_id = StringName(data["recipe_id"])
	entry.drink = data["drink"]
	entry.quantity = int(data["quantity"])
	entry.obols = int(data["obols"])
	entry.success = data["success"]
	entry.missing = int(data["missing"])
	entry.order_index = int(data["order_index"])
	entry.popularity_delta = int(data["popularity_delta"])
	entry.taken_id = StringName(data["taken_id"])
	entry.taken = int(data["taken"])
	return entry


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
