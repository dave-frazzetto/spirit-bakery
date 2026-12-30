class_name IngredientDepthRow
extends Resource
## One row of [IngredientDropSettings]: the rarity weights of what a gathering spot gives from map level
## [member from_level] on (until the next row's level). Deeper rows give rarer ingredients; how many a room gives is
## [member RoomStage.gather_total]. Weights are relative: 3 and 1 mean 75% and 25%.

## The first map level ([member MapNodeData.level]) this row applies to.
@export_range(0, 20) var from_level: int = 1
@export_group("Rarity weights")
## Weight of a spot giving a common ingredient. The four weights are relative to each other; a rarity no gatherable
## ingredient has is left out.
@export_range(0.0, 100.0, 0.1) var common: float = 1.0
## Weight of a spot giving an uncommon ingredient (0 = never at this depth).
@export_range(0.0, 100.0, 0.1) var uncommon: float = 0.0
## Weight of a spot giving a rare ingredient (0 = never at this depth).
@export_range(0.0, 100.0, 0.1) var rare: float = 0.0
## Weight of a spot giving a legendary ingredient (0 = never at this depth).
@export_range(0.0, 100.0, 0.1) var legendary: float = 0.0


## The weight of [param rarity] ([enum IngredientData.Rarity]).
func weight_of(rarity: int) -> float:
	match rarity:
		IngredientData.Rarity.COMMON:
			return common
		IngredientData.Rarity.UNCOMMON:
			return uncommon
		IngredientData.Rarity.RARE:
			return rare
		IngredientData.Rarity.LEGENDARY:
			return legendary
	return 0.0
