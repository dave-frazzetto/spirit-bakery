class_name IngredientAmount
extends Resource
## An ingredient with a quantity. Used by recipes and dungeon drop bundles.

@export var ingredient: IngredientData
@export_range(1, 99) var amount: int = 1
