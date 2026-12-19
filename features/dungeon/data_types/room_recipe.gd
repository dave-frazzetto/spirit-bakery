class_name RoomRecipe
extends Resource
## How one kind of room is stitched (`data/dungeon/recipes/*.tres`, set on [member MapNodeData.recipe]). The room is an
## entry section plus legs: a chain of connector sections ending in a terminal (an exit door bay, the feature chamber
## or a dead-end chamber). Every number a designer may want to move is here.

@export var display_name: String = "Combat room"
@export var library: SectionLibrary
@export var ramp: EncounterRamp
## The cosmetic props the rooms of this recipe may be dressed with (looks only; null = bare rooms).
@export var props: CosmeticPropLibrary

@export_group("Fights")
## Fights of a room at [member fights_base_level]; the guards of all doors count as one, the rest are optional enemies.
@export_range(1, 12) var fights_base: int = 4
@export_range(1, 20) var fights_base_level: int = 2
## Fights added per map level above the base level (fractions round).
@export_range(0.0, 3.0, 0.1) var fights_per_level: float = 1.0
@export_range(1, 12) var fights_min: int = 3
@export_range(1, 12) var fights_max: int = 7

@export_group("Shape")
## Connector sections between the start of an exit door leg and its door bay.
@export var door_connectors: Vector2i = Vector2i(1, 3)
## Perk rooms: connector sections of the leg to the feature chamber (one of them is always a hub, so the way has a branch).
@export var feature_connectors: Vector2i = Vector2i(3, 5)
## Extra dead-end legs (chambers with gathering spots and optional enemies), on top of what the fight count needs.
@export var extra_legs: Vector2i = Vector2i(0, 2)
## Chance a connector is a hub (a branch) rather than a corridor or corner.
@export_range(0.0, 1.0, 0.05) var hub_chance: float = 0.35
## Chance the way to the feature has an optional enemy standing in a gate that closes it.
@export_range(0.0, 1.0, 0.05) var blocker_chance: float = 0.5
## Chance each exit leg has such a blocker too.
@export_range(0.0, 1.0, 0.05) var exit_blocker_chance: float = 0.2
## Perk rooms: sections between the spawn and the feature chamber, counted along the way (the feature is deep).
@export_range(2, 12) var feature_min_depth: int = 4

@export_group("Props")
## Chance the room has a sacrificial well (it replaces one gathering spot).
@export_range(0.0, 1.0, 0.05) var well_chance: float = 0.5
## Most gathering spots a room keeps (the entry and feature ones always stay).
@export_range(1, 20) var gather_max: int = 7

@export_group("Validation")
## Metres: nothing important (a door, a guard, the feature) may stand inside this box around the spawn, the part of
## the ground the game camera shows. The real frustum is checked by the tests (RoomLayoutCheck).
@export var spawn_view_half: Vector2 = Vector2(24, 16)
## Where the box is centred, relative to the spawn (the camera looks a little ahead of the witch).
@export var spawn_view_offset: Vector2 = Vector2(0, -2)
## Open floor an enemy needs around it for the fight staging: the share of the disc of this radius that is free.
@export_range(1.0, 8.0, 0.5) var clearance_radius: float = 3.5
@export_range(0.0, 1.0, 0.05) var clearance_ratio: float = 0.5
## Metres a gathering spot must be within of the spawn for at least one spot.
@export_range(2.0, 12.0, 0.5) var spawn_spot_radius: float = 6.0

@export_group("Attempts")
## Rerolls (derived seeds) before giving up on the room. There is no hand-made fallback: a failed attempt costs a few
## milliseconds and most seeds pass, so this is far beyond anything that happens (the run ends with an error if it does).
@export_range(1, 2000) var max_attempts: int = 400
## Tries to place one leg before the attempt is given up.
@export_range(1, 64) var leg_attempts: int = 24


## Fights of a room at [param level]: all guards as one plus the optional enemies.
func fights_for(level: int) -> int:
	var value: int = fights_base + roundi(float(level - fights_base_level) * fights_per_level)
	return clampi(value, fights_min, fights_max)


## A number that changes whenever anything that decides the layout changes: this recipe's own values, its sections
## ([member SectionLibrary.version]) and the encounter ramp. A saved run stores it, so a retuned recipe or ramp drops
## the run instead of rebuilding rooms the saved spots and defeated enemies no longer match.
func fingerprint() -> int:
	var parts: PackedStringArray = []
	for info: Dictionary in get_property_list():
		if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_STORAGE:
			var value: Variant = get(info["name"])
			if value is Resource:
				continue
			parts.append("%s=%s" % [info["name"], var_to_str(value)])
	parts.append("library=%d" % (library.version if library != null else -1))
	if ramp != null:
		for entry: EncounterRampEntry in ramp.entries:
			parts.append("e=%s,%d,%d,%s,%s,%s" % [entry.encounter.resource_path if entry.encounter != null else "",
					entry.min_level, entry.max_level, entry.as_guard, entry.as_optional, entry.weight])
	return RoomSeed.fnv1a("\n".join(parts))
