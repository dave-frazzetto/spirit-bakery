class_name RecipeData
extends Resource
## A bakery recipe (SDD 9.4). One pastry takes [member ingredients] once (PRD bake-plan-slots: the plan is recipe
## slots with counts, no batches or yields); baking adds a crafted good with this recipe's id to GameState.

## Stable id used as the key for crafted goods in GameState.
@export var id: StringName = &""
@export var display_name: String = "Recipe"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var placeholder_color: Color = Color(0.95, 0.8, 0.55)
## What ONE pastry takes.
@export var ingredients: Array[IngredientAmount] = []
## Obols a cafe guest pays for one pastry. It also sets the recipe's cost tier
## (BakerySettings cost tier thresholds, ADR recipe-cost-tier-derived-from-walk-in-price): cafe guests order it only
## once the shop's popularity tier reaches that tier.
@export_range(0, 999) var walk_in_price: int = 0
## Hidden designer weight: how likely a walk-in or a cafe guest picks this pastry among what is left (0 = never;
## PRD cafe-and-popularity FR-9).
@export_range(0.0, 1.0, 0.05) var demand_weight: float = 0.5
## This recipe's own Pastry Time bake (SDD 14): the Heat and Stir zones, kicks, sinking and ring time. Cheap recipes
## are wide and lazy, expensive ones narrow and twitchy. Null: [member PastryTimeSettings.default_bake].
@export var bake: CauldronBakeData
