class_name MapStage
extends Resource
## One row of the map generation table: how a level of the dungeon map looks from [member from_level] on, until the
## next row starts (see [MapGenerationSettings]). Ranges are rolled per map from its seed (x = least, y = most).

## The first map level (1 = the edge of the abyss, the last = the final room) this row applies to.
@export_range(1, 99) var from_level: int = 1
## How many nodes the level has (the paths a player can choose between). A level can have at most twice the nodes of the
## level before it (a room has one or two doors).
@export var nodes: Vector2i = Vector2i(1, 3)
## Chance a node of the level holds a perk (cauldron, campfire, altar or shop) instead of only fights.
@export_range(0.0, 1.0, 0.05) var perk_share: float = 0.5
