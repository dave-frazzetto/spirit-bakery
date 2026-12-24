class_name IngredientDepthRow
extends Resource
## One row of [IngredientDropSettings]: the rarity weights of what a gathering spot gives from map level
## [member from_level] on (until the next row's level). Weights are relative: 3 and 1 mean 75% and 25%.

## The first map level ([member MapNodeData.level]) this row applies to.
@export_range(0, 20) var from_level: int = 1
@export_range(0.0, 100.0, 0.1) var common: float = 1.0
@export_range(0.0, 100.0, 0.1) var uncommon: float = 0.0
@export_range(0.0, 100.0, 0.1) var rare: float = 0.0
@export_range(0.0, 100.0, 0.1) var exotic: float = 0.0


## The weight of [param rarity] ([enum IngredientData.Rarity]).
func weight_of(rarity: int) -> float:
	match rarity:
		IngredientData.Rarity.COMMON:
			return common
		IngredientData.Rarity.UNCOMMON:
			return uncommon
		IngredientData.Rarity.RARE:
			return rare
		IngredientData.Rarity.EXOTIC:
			return exotic
	return 0.0
