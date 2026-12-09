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
