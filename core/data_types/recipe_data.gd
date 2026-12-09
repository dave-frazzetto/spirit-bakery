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
## Night slots one batch takes (Night Shift SDD 11.8c): at least 2, at most the
## night's total slots. Simple recipes 2, exotic ones 3 to 4.
@export_range(1, 24) var slot_cost: int = 2
## Pastries one batch yields before the shift grade bonus.
@export_range(1, 99) var base_yield: int = 2
## Obols paid per pastry when it fills a spirit's order (PRD bakery-day-loop FR-4). 0 = never ordered.
@export_range(0, 999) var order_price: int = 0
## Obols a walk-in or cafe guest pays for one pastry (below the order price). It also sets the recipe's cost tier
## (BakerySettings cost tier thresholds, ADR recipe-cost-tier-derived-from-walk-in-price): cafe guests order it only
## once the shop's popularity tier reaches that tier.
@export_range(0, 999) var walk_in_price: int = 0
## Hidden designer weight: how likely a walk-in or a cafe guest picks this pastry among what is left (0 = never;
## PRD cafe-and-popularity FR-9).
@export_range(0.0, 1.0, 0.05) var demand_weight: float = 0.5
