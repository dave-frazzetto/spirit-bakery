class_name CosmeticPropLibrary
extends Resource
## The cosmetic props a recipe may use (`data/dungeon/props/prop_library.tres`). An explicit list, not a directory scan
## (a web export cannot list `res://`). Props never change a room's plan or what a save stores, so this list has no
## version: a prop that would be in the way is left out ([SolidPropCheck]).

@export var props: Array[CosmeticProp] = []
## Two of the same prop stand at least this far apart, in metres (the lit ones at two exits excepted).
@export_range(0.0, 20.0, 0.5) var repeat_distance: float = 6.0

@export_group("Kept clear of solid props", "clear_")
## Metres to each side of a gate's middle that stay free, from the gate to a step behind where the witch uses it.
@export_range(0.0, 4.0, 0.1) var clear_gate: float = 1.2
## Metres round an enemy's body where it stands at first.
@export_range(0.0, 4.0, 0.05) var clear_enemy: float = 0.1
## Metres from the middle of a gathering spot, of the sacrificial well, and of a perk's centrepiece or the pentagram.
@export_range(0.0, 4.0, 0.1) var clear_spot: float = 1.1
@export_range(0.0, 4.0, 0.1) var clear_well: float = 1.5
@export_range(0.0, 4.0, 0.1) var clear_feature: float = 1.8
## Metres round the drawings of the room's walk-in find.
@export_range(0.0, 4.0, 0.1) var clear_find: float = 0.8
## Metres round the place the witch enters (Obi arrives beside her).
@export_range(0.0, 4.0, 0.1) var clear_spawn: float = 1.6
