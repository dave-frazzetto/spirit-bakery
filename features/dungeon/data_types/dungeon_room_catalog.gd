class_name DungeonRoomCatalog
extends Resource
## Which room layout each dungeon map node is played in (Explorable Abyss SDD 12).
## Edit `data/dungeon/room_catalog.tres`; the layouts live in `data/dungeon/rooms/`.

## Every non-final combat node.
@export var combat_room: PackedScene
## The final node: combat layout with the boss-guarded pentagram instead of doors.
@export var final_room: PackedScene
@export var campfire_room: PackedScene
@export var cauldron_room: PackedScene
@export var altar_room: PackedScene
## The bone shop: the blind spirit hanging in chains.
@export var shop_room: PackedScene


func scene_for(node: MapNodeData) -> PackedScene:
	if node == null:
		return null
	if node.room != null:
		return node.room
	if node.is_final:
		return final_room
	match node.kind:
		MapNodeData.Kind.CAMPFIRE:
			return campfire_room
		MapNodeData.Kind.CAULDRON:
			return cauldron_room
		MapNodeData.Kind.ALTAR:
			return altar_room
		MapNodeData.Kind.SHOP:
			return shop_room
		_:
			return combat_room
