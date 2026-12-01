class_name NightConfig
extends Resource
## Night shift configuration (Night Shift SDD 4, 11.5, 11.7). Saved as
## `data/night_shift/night_config.tres`; the planner and the night clock read it.

## Slots in one night (the eight hours of sleep). Every recipe's slot cost must
## be between 2 and this value.
@export_range(1, 24) var total_slots: int = 8
