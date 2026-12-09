class_name DrinkData
extends Resource
## One drink the cafe can brew at the espresso machine (PRD cafe-and-popularity FR-28). One `.tres` per drink in
## `data/drinks/`, listed in `data/drinks/drink_menu.tres` ([DrinkMenu]). A brewed cup is matched to its drink by
## [member shots] and [member needs_milk] ([method DrinkMenu.matching]); [member id] is what the witch carries and what
## a guest's drink bubble asks for (stage 5).

## Stable id (held items, drink bubbles). Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Drink"
## Icon shown in the witch's held badge and the guests' bubbles; the placeholder colour is shown when empty.
@export var icon: Texture2D
@export var placeholder_color: Color = Color(0.45, 0.28, 0.16)
## Espresso shots in the cup: 1 single (one grind), 2 double (two grinds).
@export_range(1, 2) var shots: int = 1
## True for a milk drink (stage 4: steamed oat milk poured on the espresso).
@export var needs_milk: bool = false
## What a guest pays for it, in Obols (also its cost tier, like a recipe's walk-in price).
@export_range(0, 999) var price: int = 1
## Bakery upgrade id that must be owned before the drink can be made or ordered (e.g. coffee_machine).
@export var requires_upgrade: StringName = &""
