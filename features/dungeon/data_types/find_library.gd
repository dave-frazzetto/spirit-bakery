class_name FindLibrary
extends Resource
## Every walk-in find and the room they keep to themselves (`data/dungeon/finds/find_library.tres`). A stitched room has
## at most one find ([FindPicker]).

const DEFAULT_PATH := "res://data/dungeon/finds/find_library.tres"

@export var finds: Array[FindData] = []
## Share of the rooms that try to hold a find; one that fits nowhere in the room is left out.
@export_range(0.0, 1.0, 0.05) var chance: float = 0.75

## How far round its wanted places a find may be shifted to fit, and in what steps, in metres.
@export_range(0.0, 4.0, 0.1) var search: float = 1.2
@export_range(0.1, 2.0, 0.1) var search_step: float = 0.4

@export_group("Kept clear", "clear_")
## Metres between a collision box and where an enemy stands.
@export_range(0.0, 6.0, 0.1) var clear_enemy_box: float = 1.6
## Metres between a drawing's foot and where an enemy stands.
@export_range(0.0, 6.0, 0.1) var clear_enemy: float = 0.8
## Metres round a door and the place the witch uses it from.
@export_range(0.0, 6.0, 0.1) var clear_door: float = 1.4
## Metres round a perk's centrepiece.
@export_range(0.0, 6.0, 0.1) var clear_feature: float = 2.5
## Metres round another gathering spot, and round the sacrificial well.
@export_range(0.0, 6.0, 0.1) var clear_spot: float = 0.7
@export_range(0.0, 6.0, 0.1) var clear_well: float = 1.6
## Metres south of a find (towards the camera) in which no giant column may stand: it would hide it.
@export_range(0.0, 20.0, 0.5) var clear_column: float = 7.0
## Metres round the place the witch enters.
@export_range(0.0, 12.0, 0.1) var clear_spawn: float = 5.0


## Kept, so a room plan does not load the finds' scenes and drawings again.
static var _default: FindLibrary


static func load_default() -> FindLibrary:
	if _default == null and ResourceLoader.exists(DEFAULT_PATH):
		_default = load(DEFAULT_PATH) as FindLibrary
	return _default
