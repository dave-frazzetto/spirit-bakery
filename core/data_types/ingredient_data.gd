class_name IngredientData
extends Resource
## A bakery ingredient (SDD 9.3).

## How rare the ingredient is in the dungeon: which gathering spots may give it is rolled by the room's depth
## ([IngredientDropSettings], `data/dungeon/ingredient_drop_settings.tres`). Separate from card rarity.
enum Rarity { COMMON, UNCOMMON, RARE, EXOTIC }

## Stable id used as the key in GameState's inventory. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Ingredient"
@export var rarity: Rarity = Rarity.COMMON
## How likely a gathering spot picks this ingredient among those of the same rarity (0 = never).
@export_range(0.0, 10.0, 0.05) var gather_weight: float = 1.0
@export var icon: Texture2D
## Optional idle animation of the icon (the substance's blinking eye), played by [ItemIcon] through [BlinkFrames].
@export var icon_animation: IconAnimation
@export var placeholder_color: Color = Color(0.9, 0.85, 0.7)
## False for ingredients that survive the night shift (they stay in the pantry
## instead of spoiling into the compost bin), like substance.
@export var spoils: bool = true
