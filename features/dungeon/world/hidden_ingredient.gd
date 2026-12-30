class_name HiddenIngredient
extends Node3D
## One ingredient lying in the tall grass, seen by nobody: [RoomWorld] puts it where [HiddenIngredientPlan] says and picks it up
## as soon as the witch walks onto it. It has no drawing, star, prompt or collision.

## Metres over the ground where its icon starts its flight to the bag, among the blades.
const FLIGHT_HEIGHT := 0.5

var ingredient: IngredientData
## Metres from it at which she finds it.
var reach: float = 0.5
var taken: bool = false


func is_found_by(witch: Node3D) -> bool:
	if taken:
		return false
	var away: Vector3 = witch.global_position - global_position
	return Vector2(away.x, away.z).length() <= reach


## Its one unit (ingredient id -> 1), once; empty afterwards.
func take() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	if not taken and ingredient != null:
		bundle[ingredient.id] = 1
	taken = true
	return bundle
