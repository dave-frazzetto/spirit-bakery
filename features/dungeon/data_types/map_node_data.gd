class_name MapNodeData
extends Resource
## One stop on the dungeon map (SDD 8.1). Designers add nodes to a
## [DungeonMapData] and connect them through [member next].

enum Kind { COMBAT, CAULDRON, CAMPFIRE, ALTAR, SHOP }

## Unique id inside the map. Run progress refers to nodes by this id.
@export var id: StringName = &""
## Column of the node (1 = start). Computed from the links by
## [method DungeonMapData.compute_levels]; not authored by hand.
@export var level: int = 1
@export var kind: Kind = Kind.COMBAT
## The last combat. Winning it ends the run.
@export var is_final: bool = false
## Centre of the node icon inside the map area, in pixels (DungeonLayout.AREA).
@export var map_position: Vector2 = Vector2.ZERO
## Ids of the nodes reachable from here (forward-only).
@export var next: Array[StringName] = []
## Combat nodes: encounter of the guard at each exit door (index = door slot; for the
## final node index 0 is the boss guarding the pentagram). A missing index or a null
## entry means "use the room layout's default encounter".
@export var guard_encounters: Array[EncounterData] = []
## Combat nodes: encounter of each optional enemy (index = optional enemy slot).
## A missing index or a null entry means "use the room layout's default encounter".
@export var optional_encounters: Array[EncounterData] = []
## The unique hand-made room played at this node (the edge of the abyss, the prologue; `data/dungeon/unique_rooms/`).
## Empty on a node with a [member recipe]: its room is stitched at run time.
@export var room: PackedScene
## A unique room's node: path (inside the room layout) of the gathering spot a sacrificial well replaces here, e.g.
## [code]WestSection/SpookyBarrel[/code]. Empty = no well. The well's id is this node's [member id].
@export var well_spot: NodePath
## How this node's room is stitched at run time ([RoomGenerator]); empty = the unique [member room] is played. There is
## no hand-made fallback: the recipe retries up to [member GenerationSettings.max_attempts] seeds.
@export var recipe: RoomRecipe


## Every room is a combat room: each node has guards at its doors and usually optional enemies. [member kind] is only
## what the room promises (its gate icon): a feature (cauldron, campfire, altar, shop) hidden inside the room, or nothing.
func has_fights() -> bool:
	return true


## True when the node may have a sacrificial well: a hand-made well spot, or a recipe that can place one.
func can_have_well() -> bool:
	return not well_spot.is_empty() or (recipe != null and recipe.settings != null and recipe.settings.can_have_well(int(kind), is_final))


## True for a node whose kind promises a feature (the perk centrepiece placed at the room's [FeatureSpot]).
func is_perk() -> bool:
	return kind != Kind.COMBAT


## True for a node that promises nothing (a plain combat node).
func is_combat() -> bool:
	return kind == Kind.COMBAT


## The kind as a lowercase word (a node id ends with it).
static func kind_name(of_kind: Kind) -> String:
	return ["combat", "cauldron", "campfire", "altar", "shop"][of_kind]


## Short label drawn on the node icon.
func get_kind_label() -> String:
	if is_final:
		return "FINAL"
	return ["COMBAT", "CAULDRON", "CAMPFIRE", "ALTAR", "SHOP"][kind]

