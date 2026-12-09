class_name StatusEffect
extends Resource
## A buff or debuff (SDD 7.5). Statuses modify numbers passing through hooks and define their own
## duration. The `.tres` is a TEMPLATE: applying it gives the target a runtime [method duplicate].
## Duration ticks down once per owner turn (the witch's at the start of her turn, an enemy's after it acts, see
## [method CombatEngine._enemy_act]) and the status wears off at 0, so a duration of N covers the owner's next N turns.

@export var id: StringName = &"status"
@export var display_name: String = "Status"
@export_multiline var description: String = ""
## Turns until it wears off (the visible counter).
@export_range(1, 99) var duration: int = 1
@export var placeholder_color: Color = Color(0.9, 0.5, 0.3)
## Never counts down (lasts the whole fight; the duration is not shown).
@export var permanent: bool = false


## Hook: outgoing damage dealt by the owner, before the target's modifiers and block.
func modify_outgoing_damage(amount: int) -> int:
	return amount


## Hook: outgoing damage dealt by the owner while the current sequence holds [param sequence_cards] player cards,
## after every [method modify_outgoing_damage]. Only called for the witch's hits on others (0 cards: not called).
func modify_sequence_damage(amount: int, _sequence_cards: int) -> int:
	return amount


## Hook: incoming damage received by the owner, before block.
func modify_incoming_damage(amount: int) -> int:
	return amount


## Re-applying a status the owner already has: refresh the duration (never stack it). Subclasses may add to it.
func merge(other: StatusEffect) -> void:
	duration = maxi(duration, other.duration)


## Short text for the apply effect / tooltips.
func describe() -> String:
	return display_name
