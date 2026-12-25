class_name IngredientDepthRow
extends Resource
## One row of [IngredientDropSettings]: the rarity weights of what a gathering spot gives from map level
## [member from_level] on (until the next row's level), and the weights of how much: 3, 6 or 9 units (a spot always takes
## three presses, each giving a third). Weights are relative: 3 and 1 mean 75% and 25%.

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
@export_group("Amount per spot")
## Weight of a spot holding 3 units (1 per press).
@export_range(0.0, 100.0, 0.1) var amount_3: float = 1.0
## Weight of a spot holding 6 units (2 per press).
@export_range(0.0, 100.0, 0.1) var amount_6: float = 0.0
## Weight of a spot holding 9 units (3 per press).
@export_range(0.0, 100.0, 0.1) var amount_9: float = 0.0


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


## The amounts a spot may hold (multiples of 3) and their weights, in the same order; only those weighted above 0.
func amount_weights() -> Dictionary[int, float]:
	var weights: Dictionary[int, float] = {}
	for pair: Array in [[3, amount_3], [6, amount_6], [9, amount_9]]:
		if float(pair[1]) > 0.0:
			weights[int(pair[0])] = float(pair[1])
	return weights
