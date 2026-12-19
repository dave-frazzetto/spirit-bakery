class_name DayProgressEntry
extends Resource
## What a good player is assumed to have at the start of one day (see [DayProgress]).

## Stars of [member DayProgress.familiar] bought, spent in [member DayProgress.star_buy_order].
@export_range(0, 60) var stars: int = 0
## Obols left over after those stars and upgrades.
@export_range(0, 99999) var obols: int = 0
## Shop popularity (0-100).
@export_range(0, 100) var popularity: int = 10
## Bakery upgrades owned (ids from data/bakery/upgrades).
@export var upgrades: Array[StringName] = []
