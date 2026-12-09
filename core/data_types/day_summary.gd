class_name DaySummary
extends RefCounted
## What happened during a day's shop opening, shown on waking (PRD bakery-day-loop FR-3). Built by DayCycle.sleep().

var day: int = 0
var shop_opened: bool = false
## Every event, in order (failed orders included).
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


func walk_ins_served() -> int:
	return _count(ShopCustomer.Kind.WALK_IN, true)


## Popularity gained (or lost, negative) over the day's events: orders collected in the shop and filled at sleep.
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
