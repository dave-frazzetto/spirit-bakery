class_name RoundWall
extends StaticBody3D
## The smooth ring of collision of a [RoundArena]. It only stops the witch: whatever plans with rects (fights, the walk grid)
## reads the arena's wall blocks behind it.


func _init() -> void:
	collision_layer = WorldLayers.SOLID
	collision_mask = 0
