class_name WellSettings
extends Resource
## Tunables of the sacrificial wells (one per room that has a well, [member RoomLayout.well_spot]). Edit
## `data/dungeon/well_settings.tres`. Rules in [WellRules].

## Bones asked for the first well fed in a run.
@export_range(0, 99) var base_price: int = 8
## Added to the price for every well already fed earlier in the run (8 / 12 / 16 by default).
@export_range(0, 99) var price_step: int = 4
## Share of max health one feeding heals (rounded down, at least [member min_heal]).
@export_range(0.0, 1.0, 0.01) var heal_fraction: float = 0.15
## The smallest heal of a feeding.
@export_range(0, 999, 1, "or_greater") var min_heal: int = 1
