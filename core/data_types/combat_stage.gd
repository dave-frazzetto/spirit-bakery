class_name CombatStage
extends RefCounted
## Where an overlay fight is acted out (Explorable Abyss SDD 7, 12). The combat
## scene stays node-free of the world: when its payload carries a stage under
## [constant CombatScene.KEY_STAGE] it draws no battlefield of its own, places
## the health / intent / block badges at [method get_screen_anchor] and asks the
## stage to move the real actors. This base class does nothing, so a fight
## without a world still plays.
##
## Slots: [constant WITCH], [constant FAMILIAR], and 0..n-1 for the enemies in
## encounter order (front to back at the start of the fight; a slot keeps its
## number when enemies in front of it die).

const WITCH := -1
const FAMILIAR := -2


## Viewport position (pixels) just above the actor in [param slot] (or just below it, see
## [method is_anchor_below]), where its badges are drawn. [constant Vector2.INF] when the slot has no actor.
func get_screen_anchor(_slot: int) -> Vector2:
	return Vector2.INF


## True when the anchor of [param slot] is just BELOW the actor (its feet) and the badges hang under it
## instead of standing on top of it. The world stage uses it for the witch and Obi, so their badges never
## cover the enemies they fight.
func is_anchor_below(_slot: int) -> bool:
	return false


## The actor in [param slot] attacks or acts towards [param target_slot]
## (same slot or unknown target: a small hop in place).
func play_lunge(_slot: int, _target_slot: int, _duration: float) -> void:
	pass


## Where the actor in [param slot] is on the screen right now (viewport pixels, the middle of its body): the
## target a card flight aims at, read every frame. [constant Vector2.INF] when the slot has no actor.
func get_screen_point(_slot: int) -> Vector2:
	return Vector2.INF


## Obi casts the witch's card (playtest 13/12): body language of [param kind] ([enum CardData.Kind]) lasting about
## [param duration] seconds. Attack: Obi bobs towards [param target_slots]; Defense: Obi spins and a ward blooms
## around the witch [param landing_delay] seconds in, when the flying card lands; Utility: Obi rises. The card
## itself flies in the combat scene (SDD 9). [param tier] is the sequence-length tier (0 none, 1 glow,
## 2 fire, 3 fireworks) and escalates the look ([CastSettings]).
func play_cast(_kind: int, _target_slots: Array[int], _tier: int, _duration: float, _landing_delay: float = 0.0) -> void:
	pass


## The actor in [param slot] is hit (shake / flash).
func play_hit(_slot: int, _duration: float) -> void:
	pass


## The actor in [param slot] falls. The world removes it for good after the fight.
func play_death(_slot: int, _duration: float) -> void:
	pass


## An enemy spawned mid-fight gets an actor in [param slot], next to the actor of [param near_slot].
func add_enemy_actor(_slot: int, _near_slot: int, _enemy: EnemyData) -> void:
	pass
