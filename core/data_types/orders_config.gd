class_name OrdersConfig
extends Resource
## Tunables for the daily spirits' orders (PRD bakery-day-loop FR-4). Edit `data/bakery/orders_config.tres`.

## Fewest orders a day brings.
@export_range(1, 20) var min_orders: int = 2
## Most orders a day brings.
@export_range(1, 20) var max_orders: int = 4
## Orders are added until the night slots they need reach at least this many (when max_orders allows).
@export_range(1, 99) var min_slots_needed: int = 6
## The orders together never need more night slots than this, when it can be avoided.
@export_range(1, 99) var max_slots_needed: int = 12
## Most night slots one order may need: keep it at or below the night's slots (NightConfig) so every order can be
## filled by one night shift.
@export_range(1, 99) var max_slots_per_order: int = 8
## Most batches one order may ask for.
@export_range(1, 10) var max_batches_per_order: int = 3
## Spirit names drawn for the customers.
@export var customer_names: Array[String] = []
## Placeholder portrait colours drawn for the customers.
@export var customer_colors: Array[Color] = []
