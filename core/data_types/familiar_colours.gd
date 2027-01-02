@tool
class_name FamiliarColours
extends Resource
## The colours a familiar gives the UI of a fight (ADR the-ui-is-one-pixel-art-set-baked-into-the-project-theme): a ramp of the
## game's palette takes the place of the bakery browns in every piece of the set. One `.tres` per familiar in
## [constant FOLDER], named after the familiar's id; tools/ui_set/bake.sh makes its theme. A fight's root control takes
## [method theme_of]; the theme only fills in the kinds whose name ends in "Familiar" (PanelFamiliar, ButtonFamiliar...), all others
## stay brown. Without that theme those kinds show [constant DEFAULT_ID]'s colours.

const FOLDER := "res://data/ui/familiar_colours"
const THEME_FOLDER := "res://data/ui/ui_set/familiars"
const DEFAULT_ID: StringName = &"obi"

## A ramp of concept_art/color_palette/spirit-bakery.gpl, by the name its four colours share ("Obi blue").
@export var ramp: String = "Obi blue"
## Colour of the text on the familiar's buttons, by its full palette name.
@export var button_text: String = "Witch white light"
## The ramp of the familiar's cards: the plain card of the discard pile ("Witch white": Obi's white pages).
@export var card_ramp: String = "Witch white"
## Colour of the number on that card, by its full palette name.
@export var card_number: String = "Obi blue dark"


## The theme with the colours of the familiar [param id] ([constant DEFAULT_ID]'s when it has none of its own).
static func theme_of(id: StringName) -> Theme:
	var path: String = "%s/%s.tres" % [THEME_FOLDER, id]
	if not ResourceLoader.exists(path):
		path = "%s/%s.tres" % [THEME_FOLDER, DEFAULT_ID]
	return load(path) as Theme
