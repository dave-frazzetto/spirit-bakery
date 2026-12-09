class_name DrinkMenu
extends Resource
## Every drink the cafe knows (PRD cafe-and-popularity FR-28). Edit `data/drinks/drink_menu.tres`; read it through
## [method DayCycle.drink_menu]. Add a drink by creating its [DrinkData] `.tres` and appending it here.

## Drinks in menu order.
@export var drinks: Array[DrinkData] = []


## The drink with [param id], or null.
func find(id: StringName) -> DrinkData:
	for drink: DrinkData in drinks:
		if drink != null and drink.id == id:
			return drink
	return null


## The first drink of the menu made of [param shots] shots, with milk when [param milk]; null when none matches.
func matching(shots: int, milk: bool) -> DrinkData:
	for drink: DrinkData in drinks:
		if drink != null and drink.shots == shots and drink.needs_milk == milk:
			return drink
	return null


## Drinks whose [member DrinkData.requires_upgrade] is in [param owned] (or empty), in menu order.
func unlocked(owned: Array[StringName]) -> Array[DrinkData]:
	var out: Array[DrinkData] = []
	for drink: DrinkData in drinks:
		if drink != null and (drink.requires_upgrade == &"" or owned.has(drink.requires_upgrade)):
			out.append(drink)
	return out
