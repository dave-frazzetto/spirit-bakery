class_name GenerationSettings
extends Resource
## THE place to tune the dungeon generator (`data/dungeon/generation_settings.tres`, set on every [RoomRecipe]).
##
## What a generated room holds depends on the scenario (the room kind: combat, cauldron, campfire, altar, shop) and on the
## progression (the map level of the node: how many rooms deep it is): [member scenarios] hold one [RoomScenario] per
## kind, each a table of [RoomStage] rows by level (fights, gathering spots, wells, shape, cosmetic density). The rest of
## this file holds what does not change with depth: the checks every room must pass and how often the generator retries.
##
## Print what a table gives with `tools/rooms/generation_report.gd` (see the section README).

@export var scenarios: Array[RoomScenario] = []
## The table of the FINAL room (the node with `is_final`: its entry section, the way to the boss hall and the optional
## fights on the side). One set of rows by level like a scenario; its `kind` is ignored. Empty = the combat table rules it.
@export var final_scenario: RoomScenario

@export_group("Checks")
## Perk rooms: sections between the spawn and the feature chamber, counted along the way (the feature is deep).
@export_range(2, 12) var feature_min_depth: int = 4
## The final room: sections between the spawn and the boss hall, counted along the way (the boss is deep).
@export_range(2, 12) var boss_min_depth: int = 4
## Metres: nothing important (a door, a guard, the feature) may stand inside this box around the spawn, the part of
## the ground the game camera shows. The real frustum is checked by the tests (RoomLayoutCheck).
@export var spawn_view_half: Vector2 = Vector2(24, 16)
## Where the box is centred, relative to the spawn (the camera looks a little ahead of the witch).
@export var spawn_view_offset: Vector2 = Vector2(0, -2)
## Open floor an enemy needs around it for the fight staging: the share of the disc of this radius that is free.
@export_range(1.0, 8.0, 0.5) var clearance_radius: float = 3.5
@export_range(0.0, 1.0, 0.05) var clearance_ratio: float = 0.5

@export_group("Attempts")
## Rerolls (derived seeds) before giving up on the room. There is no hand-made fallback: a failed attempt costs a few
## milliseconds and most seeds pass, so this is far beyond anything that happens (the run ends with an error if it does).
@export_range(1, 2000) var max_attempts: int = 400
## Tries to place one leg before the attempt is given up.
@export_range(1, 64) var leg_attempts: int = 24


## The row that rules a room of [param kind] at map [param level]. A kind without a scenario uses the combat one.
## [param final]: the final room, ruled by [member final_scenario] (the combat table when there is none).
func stage_for(kind: int, level: int, final: bool = false) -> RoomStage:
	var scenario: RoomScenario = final_scenario if final and final_scenario != null else scenario_for(kind)
	return scenario.stage_for(level) if scenario != null else null


## The scenario that rules rooms of [param kind]: its own, else the combat one (null when there is neither).
func scenario_for(kind: int) -> RoomScenario:
	var fallback: RoomScenario = null
	for scenario: RoomScenario in scenarios:
		if scenario == null:
			continue
		if int(scenario.kind) == kind:
			return scenario
		if scenario.kind == MapNodeData.Kind.COMBAT:
			fallback = scenario
	return fallback


## True when a room of [param kind] can get a sacrificial well at some level.
func can_have_well(kind: int, final: bool = false) -> bool:
	var scenario: RoomScenario = final_scenario if final and final_scenario != null else scenario_for(kind)
	if scenario == null:
		return false
	for stage: RoomStage in scenario.stages:
		if stage != null and stage.well_chance > 0.0:
			return true
	return false


## A number that changes whenever any value in the table or the checks changes (part of [method RoomRecipe.fingerprint]).
func fingerprint() -> int:
	var parts: PackedStringArray = []
	_describe(self, parts)
	var all: Array[RoomScenario] = scenarios.duplicate()
	all.append(final_scenario)
	for scenario: RoomScenario in all:
		if scenario == null:
			continue
		_describe(scenario, parts)
		for stage: RoomStage in scenario.stages:
			if stage != null:
				_describe(stage, parts)
	return RoomSeed.fnv1a("\n".join(parts))


static func _describe(resource: Resource, parts: PackedStringArray) -> void:
	for info: Dictionary in resource.get_property_list():
		if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_STORAGE:
			var value: Variant = resource.get(info["name"])
			if value is Resource or (value is Array and not (value as Array).is_empty() and (value as Array)[0] is Resource):
				continue
			parts.append("%s=%s" % [info["name"], var_to_str(value)])
