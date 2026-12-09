class_name ConstellationData
extends Resource
## One constellation of a familiar's star chart (PRD familiar-constellations): a named branch of stars growing from
## the chart's root star. An unrevealed one is drawn as faint outlines with a hint and none of its stars can be lit;
## nothing reveals one yet (a later feature will).

## Stable id, referenced by [member StarData.constellation].
@export var id: StringName = &""
@export var display_name: String = "Constellation"
## False: obfuscated (faint, blurred stars, no lines, only [member hint]); its stars cannot be lit.
@export var revealed: bool = false
## Line shown over an unrevealed constellation.
@export var hint: String = ""
