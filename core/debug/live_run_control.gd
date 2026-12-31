class_name LiveRunControl
extends RefCounted
## What the debug menu may do to the dungeon run that is live right now (ADR debug-menu-reaches-the-live-run-through-
## a-core-contract). A base class with no behaviour: the dungeon host registers a subclass in [LiveSession] while a
## run is active, so the debug menu (a feature) never reaches into the dungeon's internals. Every change applies from
## the next fight; the persistent [GameState] is not touched by these calls.


## The run's deck (a copy: change it with [method set_deck]).
func get_deck() -> Array[CardData]:
	return []


## Replaces the run's deck.
func set_deck(_cards: Array[CardData]) -> void:
	pass


func get_health() -> int:
	return 0


func get_max_health() -> int:
	return 0


## The base max HP (before the stars' bonus).
func get_base_max_health() -> int:
	return 0


## False while the run's health cannot be edited (a fight is on: its health is the fight's, see [LiveFightControl]).
func can_set_health() -> bool:
	return false


## Sets the run's current health (0 ends the run like a lost fight once play resumes).
func set_health(_value: int) -> void:
	pass


## Sets the base max HP (before the stars' bonus); current HP moves by the same delta as the max.
func set_base_max_health(_value: int) -> void:
	pass


## Re-reads the lit familiar stars into the run (sacrifice, start Block, heal after a won fight, sequence damage,
## max HP).
func refresh_familiar_modifiers() -> void:
	pass


## The run's bones (spendable).
func get_bones() -> int:
	return 0


## Obi's level in the run.
func get_level() -> int:
	return 0


## Adds [param amount] bones, counted as earned (Obi's EXP): levels reached give their card offers at the next safe
## moment (when play resumes while exploring).
func add_bones(_amount: int) -> void:
	pass


## Adds exactly the bones Obi needs for his next level (its card offer as with [method add_bones]).
func add_level() -> void:
	pass


## The rarity forced on each slot of the next level-up offers ([enum CardData.Rarity], -1 = rolled); empty = all rolled.
func get_forced_rarities() -> Array[int]:
	return []


func set_forced_rarities(_rarities: Array[int]) -> void:
	pass


## The seed the dungeon map of the run was generated from (-1: the map is not generated, e.g. injected by a test).
func get_map_seed() -> int:
	return -1


## The seed of the stitched room the witch is in (-1: a hand-made room).
func get_room_seed() -> int:
	return -1


## Rebuilds the stitched room from [param seed_value] (-1: the node's own seed). False when it cannot (not exploring,
## or a hand-made room).
func rebuild_room(_seed_value: int) -> bool:
	return false


## Removes every enemy of the room the witch is in, as if beaten but without rewards: its doors open and its pentagram leads home.
## Returns how many groups went, -1 when it cannot (not exploring).
func remove_room_enemies() -> int:
	return -1
