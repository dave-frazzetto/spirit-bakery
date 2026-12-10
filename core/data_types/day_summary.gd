class_name DaySummary
extends RefCounted
## What happened at the shop during a day, shown on waking (PRD bakery-day-loop FR-3, PRD cafe-and-popularity FR-5).
## Built by DayCycle.sleep() from the day's shop log.

var day: int = 0
## True when the shop was open that day: the order spirits came to the shop front or the cafe session was held.
var shop_opened: bool = false
## The day's shop log, in order: orders collected or failed (at the shop front or filled at sleep), cafe guests' bubbles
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
