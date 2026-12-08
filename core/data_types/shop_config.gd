class_name ShopConfig
extends Resource
## Tunables for the shop opening (PRD bakery-day-loop FR-8, FR-10). Edit `data/bakery/shop_config.tres`.

## Walk-in customers that come after the order customers each day.
@export_range(0, 50) var walk_in_customers: int = 3
## Shop front pacing: seconds one customer takes to play.
@export_range(0.1, 10.0, 0.1) var seconds_per_customer: float = 1.5
