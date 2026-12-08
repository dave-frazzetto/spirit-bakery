class_name ShopCustomer
extends RefCounted
## One event of the shop opening (PRD bakery-day-loop FR-7, FR-8): an order collected (or failed) or a walk-in.
## Computed once by ShopOpening when the shop opens; DayCycle applies events one by one.

enum Kind { ORDER, WALK_IN }

var kind: Kind = Kind.ORDER
var customer_name: String = ""
var customer_color: Color = Color.WHITE
## Order: the ordered recipe. Walk-in: what was bought, &"" if nothing was left.
var recipe_id: StringName = &""
## Pastries taken from stock when successful (order: the ordered quantity, also shown when failed).
var quantity: int = 0
## Obols paid; 0 when failed.
var obols: int = 0
var success: bool = false
## Failed order: how many pastries were missing (0 when successful or for walk-ins).
var missing: int = 0
## Index into the day's orders, -1 for walk-ins.
var order_index: int = -1
## Obols a walk-in pays for a drink (cafe upgrades, BakeryModifiers.drink_income), paid even when no pastry was
## left; 0 for orders.
var drink_obols: int = 0


## Pastries this event takes from stock (0 when failed).
func pastries_taken() -> int:
	return quantity if success else 0


## Obols this event pays in all: the pastries when successful plus the drink.
func total_obols() -> int:
	return (obols if success else 0) + drink_obols
