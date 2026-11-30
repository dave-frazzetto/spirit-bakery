class_name EnemyData
extends Resource
## An enemy type (SDD 7.7). Duplicate a file, tweak values, add it to an encounter.

@export var display_name: String = "Enemy"
## Sprite. When empty a labelled coloured block is drawn.
@export var sprite: Texture2D
## Placeholder colour used while there is no sprite.
@export var placeholder_color: Color = Color(0.5, 0.3, 0.6)
@export_range(1, 999) var max_health: int = 20
## Ordered action loop, cycled through turn after turn.
@export var actions: Array[EnemyActionData] = []
