class_name IngredientData
extends Resource
## A bakery ingredient (SDD 9.3).

enum Category { COMMON, SPOOKY, RARE }

## Stable id used as the key in GameState's inventory. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Ingredient"
@export var category: Category = Category.COMMON
@export var icon: Texture2D
## Optional idle animation of the icon (the substance's blinking eye), played by [ItemIcon] through [BlinkFrames].
@export var icon_animation: IconAnimation
@export var placeholder_color: Color = Color(0.9, 0.85, 0.7)
## False for ingredients that survive the night shift (they stay in the pantry
## instead of spoiling into the compost bin), like substance.
@export var spoils: bool = true
