class_name MapNodeData
extends Resource
## One stop on the dungeon map (SDD 8.1). Designers add nodes to a
## [DungeonMapData] and connect them through [member next].

enum Kind { COMBAT, CAULDRON, CAMPFIRE, ALTAR }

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
## Combat nodes: the fight. Empty means "combat scene default".
@export var encounter: EncounterData
## Combat nodes: ingredient bundle added to GameState when the fight is won.
@export var drops: Array[IngredientAmount] = []


func is_combat() -> bool:
	return kind == Kind.COMBAT


func is_perk() -> bool:
	return kind != Kind.COMBAT


## Short label drawn on the node icon.
func get_kind_label() -> String:
	if is_final:
		return "FINAL"
	return ["COMBAT", "CAULDRON", "CAMPFIRE", "ALTAR"][kind]


## Scene id of the perk scene for this node (empty for combat).
func get_perk_scene_id() -> StringName:
	match kind:
		Kind.CAULDRON:
			return &"cauldron"
		Kind.CAMPFIRE:
			return &"campfire"
		Kind.ALTAR:
			return &"altar"
	return &""
