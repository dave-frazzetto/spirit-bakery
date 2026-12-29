class_name MapNodeData
extends Resource
## One stop on the dungeon map (SDD 8.1). Designers add nodes to a
## [DungeonMapData] and connect them through [member next].

## START is the edge of the abyss, the hand-made first room (a mandatory fight and the first gathering); every other node
## holds a perk (cauldron, campfire, altar, shop) or the miniboss.
enum Kind { START, CAULDRON, CAMPFIRE, ALTAR, SHOP, MINIBOSS }

## Unique id inside the map. Run progress refers to nodes by this id.
@export var id: StringName = &""
## Row of the node on the map, top to bottom (1 = start). Computed from the links by
## [method DungeonMapData.compute_levels]; not authored by hand.
@export var level: int = 1
@export var kind: Kind = Kind.START
## The last room. Winning its fight ends the run.
@export var is_final: bool = false
## Centre of the node icon inside the map area, in pixels ([method DungeonMapData.position_of]).
@export var map_position: Vector2 = Vector2.ZERO
## Ids of the nodes reachable from here (forward-only).
@export var next: Array[StringName] = []
## The unique hand-made room played at this node (the edge of the abyss, the prologue; `data/dungeon/unique_rooms/`).
## Empty on a node with a [member recipe]: its room is stitched at run time.
@export var room: PackedScene
## How this node's room is stitched at run time ([RoomGenerator]); empty = the unique [member room] is played. There is
## no hand-made fallback: the recipe retries up to [member GenerationSettings.max_attempts] seeds.
@export var recipe: RoomRecipe


## True when the node may have a sacrificial well: its recipe's tables can place one (a hand-made room has none).
func can_have_well() -> bool:
	return recipe != null and recipe.settings != null and recipe.settings.can_have_well(int(kind), is_final)


## True for a node whose kind promises a feature (the perk centrepiece placed at the room's [FeatureSpot]).
func is_perk() -> bool:
	return kind == Kind.CAULDRON or kind == Kind.CAMPFIRE or kind == Kind.ALTAR or kind == Kind.SHOP


## True for the miniboss room: its way ends in a den with one hard extra fight, and winning it pays a rare card pick.
func is_miniboss() -> bool:
	return kind == Kind.MINIBOSS


## True for the first node (the edge of the abyss).
func is_start() -> bool:
	return kind == Kind.START


## The kind as a lowercase word (a node id ends with it).
static func kind_name(of_kind: Kind) -> String:
	return ["start", "cauldron", "campfire", "altar", "shop", "miniboss"][of_kind]


## Short label drawn on the node icon.
func get_kind_label() -> String:
	if is_final:
		return "FINAL"
	return ["START", "CAULDRON", "CAMPFIRE", "ALTAR", "SHOP", "MINIBOSS"][kind]

