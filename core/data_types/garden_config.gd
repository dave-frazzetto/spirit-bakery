class_name GardenConfig
extends Resource
## Tunables for the kitchen garden (PRD bakery-day-loop FR-15, Open Garden). Edit `data/bakery/garden_config.tres`.

## Compost items the garden turns into one ingredient each morning.
@export_range(1, 99) var compost_per_ingredient: int = 3
## Most ingredients the garden grows in one morning.
@export_range(0, 99) var max_ingredients_per_day: int = 3
## Ingredients the garden may grow, drawn at random (common ones).
@export var ingredients: Array[IngredientData] = []
