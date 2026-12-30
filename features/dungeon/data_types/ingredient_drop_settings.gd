class_name IngredientDropSettings
extends Resource
## What the dungeon gives for the bakery (ADR ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth):
## what a gathering spot gives, rolled by the room's depth, and the Substance every won enemy drops by its role.
## Edit `data/dungeon/ingredient_drop_settings.tres`: this one file tunes how often common, uncommon, rare and legendary
## ingredients are found. Which rarity an ingredient has is set on the ingredient itself (`data/ingredients/`). Rules in
## [IngredientDrops].

const DEFAULT_PATH := "res://data/dungeon/ingredient_drop_settings.tres"

static var _cached: IngredientDropSettings

@export_group("Gathering")
## The ingredients gathering spots may give; each one's [member IngredientData.rarity] and
## [member IngredientData.gather_weight] decide how often. Substance is never here: it comes from fights only.
@export var ingredients: Array[IngredientData] = []
## Rarity weights by map level, one row per level band (the row with the highest [member IngredientDepthRow.from_level]
## at or below the room's level applies; below every row, the first one).
## A spot holds one ingredient: a rarity by its depth row's weights, then an ingredient of it. How many units is the
## room's matter ([member RoomStage.gather_total]).
@export var depth_rows: Array[IngredientDepthRow] = []

@export_group("Hidden in the tall grass")
## Share of the rooms with tall grass where one ingredient lies hidden in it ([HiddenIngredientPlan]), one unit of a rarity by
## the room's depth, on top of what the room's spots hold. A little fewer get one: a room may have no fitting place.
@export_range(0.0, 1.0, 0.05) var grass_share: float = 0.5
## How far from the middle of its patch it may lie (1 = at the patch's end).
@export_range(0.0, 1.0, 0.05) var grass_inside: float = 0.5
## Metres it keeps from the shortest ways to the doors, which everybody walks.
@export_range(0.0, 10.0, 0.1) var grass_off_way: float = 2.5
## Metres from it at which the witch picks it up.
@export_range(0.1, 2.0, 0.05) var grass_reach: float = 0.5

@export_group("Substance")
## Substance each enemy of a won fight drops, by the role of the fight in its room (enemies spawned mid-fight drop
## nothing). The first room's guard always drops at least what its supplied recipe needs ([RecipeSupplySpots]).
## Per enemy of an optional fight.
@export_range(0, 99) var substance_optional: int = 1
## Per enemy of a door guard's fight.
@export_range(0, 99) var substance_guard: int = 2
## Per enemy of the miniboss den's fight.
@export_range(0, 99) var substance_miniboss: int = 3
## Per enemy of the final boss fight.
@export_range(0, 99) var substance_boss: int = 5


## The shared settings file (a blank one when it is missing).
static func load_default() -> IngredientDropSettings:
	if _cached == null:
		var loaded: IngredientDropSettings = load(DEFAULT_PATH) as IngredientDropSettings
		_cached = loaded if loaded != null else IngredientDropSettings.new()
	return _cached


## The depth row for map level [param level] (null when there is none): the highest band at or below it, else the
## lowest band.
func row_for(level: int) -> IngredientDepthRow:
	var at_or_below: IngredientDepthRow = null
	var lowest: IngredientDepthRow = null
	for row: IngredientDepthRow in depth_rows:
		if row == null:
			continue
		if lowest == null or row.from_level < lowest.from_level:
			lowest = row
		if row.from_level <= level and (at_or_below == null or row.from_level > at_or_below.from_level):
			at_or_below = row
	return at_or_below if at_or_below != null else lowest
