class_name RoomRecipe
extends Resource
## How one kind of room is stitched (`data/dungeon/recipes/*.tres`, set on [member MapNodeData.recipe]). The room is an
## entry section plus legs: a chain of connector sections ending in a terminal (an exit door bay, the feature chamber
## or a dead-end chamber). The numbers live in [member settings].

@export var display_name: String = "Miniboss room"
@export var library: SectionLibrary
@export var ramp: EncounterRamp
## The cosmetic props the rooms of this recipe may be dressed with (looks only; null = bare rooms).
@export var props: CosmeticPropLibrary

## Every number of the generator (fights, gathering spots, wells, shape, checks) by scenario and progression: the one
## shared `data/dungeon/generation_settings.tres`.
@export var settings: GenerationSettings


## The row of the generation table that rules a room of [param kind] at [param level] ([param final]: the final room).
func stage_for(kind: int, level: int, final: bool = false) -> RoomStage:
	return settings.stage_for(kind, level, final) if settings != null else null


## A number that changes whenever anything that decides the layout changes: this recipe's own values, the generation
## settings, its sections ([member SectionLibrary.version]) and the encounter ramp. A saved run stores it, so a retuned recipe or ramp drops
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
	parts.append("settings=%d" % (settings.fingerprint() if settings != null else -1))
	if ramp != null:
		for entry: EncounterRampEntry in ramp.entries:
			parts.append("e=%s,%d,%d,%s,%s,%s,%s" % [entry.encounter.resource_path if entry.encounter != null else "",
					entry.min_level, entry.max_level, entry.as_guard, entry.as_optional, entry.as_miniboss, entry.weight])
	return RoomSeed.fnv1a("\n".join(parts))
