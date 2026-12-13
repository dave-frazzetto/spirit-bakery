class_name StatusEffect
extends Resource
## A buff or debuff (SDD 7.5, SDD 6 dreams card pool FR-7). The `.tres` is a TEMPLATE: applying it gives the target a
## runtime [method duplicate].
## Every status lasts until the END OF ITS OWNER'S TURN: the current turn when gained during it, otherwise the owner's
## next turn. At the end of each owner turn all of its statuses expire (the witch's in [method CombatEngine._end_turn],
## an enemy's at the end of [method CombatEngine._enemy_act]). Re-applying adds stacks; the stack count is the badge
## number. Statuses only change numbers through hooks; permanent bonuses are traits, not statuses.

@export var id: StringName = &"status"
@export var display_name: String = "Status"
@export_multiline var description: String = ""
@export var placeholder_color: Color = Color(0.9, 0.5, 0.3)
## Whether the badge shows the stack count (Sleep and Charm do not stack visually: name only).
@export var shows_stacks: bool = true
## How many stacks the owner has. Runtime state, stored so [method duplicate] copies it (clones, previews).
@export_storage var stacks: int = 1


## Hook: flat damage added to every hit the owner deals (before multipliers).
func flat_damage_bonus() -> int:
	return 0


## Hook: factor on every direct hit the owner deals, applied last (Weak). 1.0 = unchanged.
func damage_factor() -> float:
	return 1.0


## Hook: incoming damage received by the owner, before block.
func modify_incoming_damage(amount: int) -> int:
	return amount


## Re-applying a status the owner already has: the stacks add up.
func merge(other: StatusEffect) -> void:
	stacks += other.stacks


## Short text for the apply effect / tooltips.
func describe() -> String:
	return display_name
