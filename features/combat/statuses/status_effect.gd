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
## The badge art, shown in the status row and on an enemy intent that applies this status. Every status has one
## (`assets/art/statuses/<id>.png`, drawn by `tools/art/build_status_icons.gd` until real art replaces it).
@export var icon: Texture2D
## Whether the badge shows the stack count (Sleep and Tempt do not stack visually: name only).
@export var shows_stacks: bool = true
## Marks a harmful status: Cleanse ([CleanseEffect]) removes every debuff of the witch. Frail and Poison always
## count (see [method is_debuff]); set this on any other harmful status.
@export var debuff: bool = false
## Most stacks the owner can have. 0 = no limit.
@export_range(0, 99) var max_stacks: int = 0
## Lasts until the START of its owner's next turn instead of the end of its turn, like block (Recoil: gained on the witch's
## turn, it has to cover the enemies' turn).
@export var until_next_turn: bool = false
## How many stacks the owner has. Runtime state, stored so [method duplicate] copies it (clones, previews).
@export_storage var stacks: int = 1


## Whether this status is harmful, so a cleanse removes it ([member debuff]; Frail and Poison override it).
func is_debuff() -> bool:
	return debuff


## Hook: flat damage added to every hit the owner deals (before multipliers).
func flat_damage_bonus() -> int:
	return 0


## Hook: factor on every direct hit the owner deals, applied last (Frail). 1.0 = unchanged.
func damage_factor() -> float:
	return 1.0


## Hook: factor on the block the owner GAINS, whoever gives it; the result is rounded down (Frail). 1.0 = unchanged.
## Read through [method DamageCalc.block_gain].
func block_factor() -> float:
	return 1.0


## Hook: health the owner loses at the end of its turn, ignoring block (Poison). 0 = none. Read by
## [method CombatEngine._tick_status_damage] (the witch at the end of her turn, an enemy at the start of its turn).
func end_of_turn_damage() -> int:
	return 0


## Hook: health the owner loses, ignoring block and Shield, each time a damage effect hits it (Bleed). 0 = none. Read by
## [method EffectContext.deal_damage] after the hit lands.
func damage_per_hit_taken() -> int:
	return 0


## Hook: incoming damage received by the owner, before block.
func modify_incoming_damage(amount: int) -> int:
	return amount


## Re-applying a status the owner already has: the stacks add up, to [member max_stacks] at most.
func merge(other: StatusEffect) -> void:
	set_stacks(stacks + other.stacks)


## Sets the stacks, never above [member max_stacks].
func set_stacks(count: int) -> void:
	stacks = mini(count, max_stacks) if max_stacks > 0 else count


## Short text for the apply effect / tooltips.
func describe() -> String:
	return display_name
