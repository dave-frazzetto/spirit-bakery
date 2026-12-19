@tool
class_name CosmeticSlot
extends Marker3D
## A place in a room section where the generator may stand a cosmetic prop ([CosmeticProp]). Only a marker: the
## assembler replaces it with the picked prop (or removes it when the slot stays empty), so a built room holds none.
## Place it where nothing else stands: clear of gathering spots, enemies, doors and sockets (see [SectionLint]).

## Floor: free-standing on the ground. Wall: close to a wall (hung on it or leaning at its foot).
@export var placement: CosmeticProp.Placement = CosmeticProp.Placement.FLOOR
## The biggest prop the slot takes.
@export var max_size: CosmeticProp.Size = CosmeticProp.Size.SMALL
## Chance that the slot gets a prop at all, so two rooms of the same sections do not look alike.
@export_range(0.0, 1.0, 0.05) var fill_chance: float = 0.8
