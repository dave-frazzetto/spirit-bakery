class_name DaySummary
extends RefCounted
## What happened during a day's shop opening, shown on waking (PRD bakery-day-loop FR-3). Built by DayCycle.sleep().

var day: int = 0
var shop_opened: bool = false
## Every event, in order (failed orders included).
var customers: Array[ShopCustomer] = []
## Recipe id -> pastries sent to compost.
var leftovers: Dictionary[StringName, int] = {}
var obols_earned: int = 0


func orders_filled() -> int:
	return _count(ShopCustomer.Kind.ORDER, true)


func orders_failed() -> int:
	return _count(ShopCustomer.Kind.ORDER, false)


func walk_ins_served() -> int:
	return _count(ShopCustomer.Kind.WALK_IN, true)


func _count(kind: ShopCustomer.Kind, success: bool) -> int:
	var n: int = 0
	for c: ShopCustomer in customers:
		if c != null and c.kind == kind and c.success == success:
			n += 1
	return n
