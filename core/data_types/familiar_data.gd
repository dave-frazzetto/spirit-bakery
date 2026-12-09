class_name FamiliarData
extends Resource
## One familiar of the witch (the spell book's Familiars section). One `.tres` per familiar in `data/familiars/`,
## listed in `data/familiars/familiar_roster.tres`. Obi is the only one revealed for now; the others are shown as
## dark "?" medallions until a later feature reveals them. A revealed familiar has a [member star_chart] whose lit
## stars boost the witch (PRD familiar-constellations, rules in core/familiars).

## Stable id. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Familiar"
## The line shown under the medallions when this familiar is selected.
@export_multiline var flavour: String = ""
## Medallion colour while there is no portrait.
@export var placeholder_color: Color = Color(0.4, 0.45, 0.6)
## Medallion portrait; the placeholder colour is drawn when empty.
@export var portrait: Texture2D
## False: shown as an unknown "?" familiar (name, flavour and portrait hidden).
@export var revealed: bool = false
## Optional line shown under "Unknown familiar" for an unrevealed one.
@export var hint: String = ""
## The familiar's star chart (null for an unknown familiar or one without stars yet).
@export var star_chart: StarChartData
