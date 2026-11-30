class_name RecipeData
extends Resource
## A bakery recipe (SDD 9.4). Crafting one consumes the ingredients and adds one
## crafted good with this recipe's id to GameState.

## Stable id used as the key for crafted goods in GameState.
@export var id: StringName = &""
@export var display_name: String = "Recipe"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var placeholder_color: Color = Color(0.95, 0.8, 0.55)
@export var ingredients: Array[IngredientAmount] = []
