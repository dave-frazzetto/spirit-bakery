class_name EncounterRampEntry
extends Resource
## One encounter of the [EncounterRamp]: where in the dungeon it may appear.

@export var encounter: EncounterData
## The map levels it fits (levels count from 1 at the edge of the abyss).
@export_range(1, 99) var min_level: int = 2
@export_range(1, 99) var max_level: int = 99
@export var as_guard: bool = true
@export var as_optional: bool = true
## The hard extra fight of a miniboss room (such an entry is usually neither a guard nor an optional enemy).
@export var as_miniboss: bool = false
@export_range(0.0, 10.0, 0.1) var weight: float = 1.0
