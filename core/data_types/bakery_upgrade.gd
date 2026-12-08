class_name BakeryUpgrade
extends Resource
## One bakery upgrade bought with Obols (PRD bakery-day-loop FR-12, FR-15). One `.tres` per upgrade in
## `data/bakery/upgrades/`, listed in `data/bakery/upgrade_catalog.tres`. Each is bought once; owned ids live in
## `GameState.bakery_upgrades`. Effects of every owned upgrade are summed by [BakeryModifiers].

## Stable id stored in GameState.bakery_upgrades. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Upgrade"
@export_multiline var description: String = ""
## Card icon; the placeholder colour is shown when empty.
@export var icon: Texture2D
@export var placeholder_color: Color = Color(0.8, 0.7, 0.5)
## Price in Obols.
@export_range(0, 9999) var cost: int = 100
## Upgrade ids that must all be owned before this one is shown in the shop.
@export var requires: Array[StringName] = []

@export_group("Effects")
## Walk-in customers added to each shop opening.
@export_range(0, 20) var extra_walk_ins: int = 0
## Pastries added to every baked batch.
@export_range(0, 20) var extra_yield_per_batch: int = 0
## Obols every walk-in pays for a drink (summed over owned upgrades).
@export_range(0, 50) var drink_income: int = 0
## Ingredients no longer spoil into the compost after the night shift.
@export var ingredients_never_spoil: bool = false
## Tables and chairs appear in the shop front.
@export var unlocks_cafe_tables: bool = false
## The kitchen garden appears: each morning it turns compost into ingredients (GardenConfig).
@export var unlocks_garden: bool = false
