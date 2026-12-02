class_name WorldLayers
extends RefCounted
## Physics layer bits shared by the dungeon room prefabs.

## Walls, closed doors, enemy bodies, props: what the witch cannot walk through.
const SOLID: int = 1
## The witch. Triggers and interaction areas watch only this layer.
const WITCH: int = 2
