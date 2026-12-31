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

## Emitted when the home ease finished or was cleared (see [method camera_ease]).
signal eased_home

const WITCH := -1
const FAMILIAR := -2
## Added to an enemy slot, the key of the badge column hanging under its feet in [method resolve_badge_anchors] and in
## the sizes handed to it (see [method splits_badges]).
const FEET_KEY := 1000

## Camera moments the combat scene names (SDD 9). The scene only says WHICH moment; the stage decides the camera.
## VICTORY is the short ease towards the party under the Victory banner of a won depth fight; the stage holds that
## pose until the host releases the camera.
enum Shot { HOME, ENEMY_ACT, KICK, VICTORY }


## The key of the feet column of enemy [param slot] (see [constant FEET_KEY]).
static func feet_key(slot: int) -> int:
	return FEET_KEY + slot


## Viewport position (pixels) just above the actor in [param slot] (or just below it, see
## [method is_anchor_below]), where its badges are drawn. [constant Vector2.INF] when the slot has no actor.
## With [method splits_badges] this is where the HEAD column (the intent and the health bar) stands.
func get_screen_anchor(_slot: int) -> Vector2:
	return Vector2.INF


## True when the badges of [param slot] are split in two columns: the intent and the health bar stay over the actor's
## head (at [method get_screen_anchor]), what the combatant carries (block, statuses with their stacks, shield
## charges, Swell, passive and on-death traits) hangs under its feet (at [method get_feet_anchor]). Enemies of a world
## stage; the witch and Obi keep one column.
func splits_badges(_slot: int) -> bool:
	return false


## Viewport position (pixels) just under the feet of the actor in [param slot], where its feet column hangs (see
## [method splits_badges]). [constant Vector2.INF] when the slot has no actor.
func get_feet_anchor(_slot: int) -> Vector2:
	return Vector2.INF


## True when the anchor of [param slot] is just BELOW the actor (its feet) and the badges hang under it
## instead of standing on top of it. The world stage uses it for the witch and Obi, so their badges never
## cover the enemies they fight.
func is_anchor_below(_slot: int) -> bool:
	return false


## Where the badges of [param sizes] (slot -> badge size in pixels) are drawn this frame: the raw
## [method get_screen_anchor] of each slot, or, on a stage that slides overlapping badges apart (SDD 9, D8), the anchor
## plus an eased offset. [param delta] <= 0 moves nothing (a peek); [param snap] jumps to the final places (first
## placement, instant play). Anchors that other code reads (aim, flights, juice) stay the raw ones. [param sizes]
## holds one column per slot and, for a slot that [method splits_badges], one more under [method feet_key].
func resolve_badge_anchors(sizes: Dictionary[int, Vector2], _delta: float, _snap: bool = false) -> Dictionary[int, Vector2]:
	var anchors: Dictionary[int, Vector2] = {}
	for slot: int in sizes:
		anchors[slot] = get_feet_anchor(slot - FEET_KEY) if slot >= FEET_KEY else get_screen_anchor(slot)
	return anchors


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


## An enemy spawned mid-fight gets an actor in [param slot], next to the actor of [param near_slot]; [param in_front]: on
## the witch's side of it (it takes the front place).
func add_enemy_actor(_slot: int, _near_slot: int, _enemy: EnemyData, _in_front: bool = false) -> void:
	pass


## The familiar leaves the stage (swallowed: a hop, then it fades) or comes back. While it is away its slot keeps its
## anchor (the Paw button stays there) and the witch casts her cards herself.
func show_familiar(_present: bool, _duration: float) -> void:
	pass


## The camera moment [param shot] on [param slot], [param intensity] and [param duration] already scaled by
## [ShotPlan] (ENEMY_ACT: push strength 0..1 towards the enemy in the slot; KICK: camera offset amplitude; HOME:
## re-frame from the living actors if needed (pulling back until everyone fits, never moving an actor), then ease
## back to the home shot). A shot never waits for the camera.
func play_shot(_shot: int, _slot: int, _intensity: float, _duration: float) -> void:
	pass


## Snaps the camera exactly to the stored home shot and clears any kick. The settle before input comes back, and
## the first thing every fight exit does.
func clear_shots() -> void:
	pass


## The settings the shots are planned with ([ShotPlan]); null when this stage has no camera of its own, which
## means no shots (the Combat Test).
func get_shot_settings() -> FightCameraSettings:
	return null


## True when the fight is staged in depth (a home shot exists); false in the flat-row fallback.
func is_depth_staged() -> bool:
	return false


## True when the living group changed (an enemy spawned or died) and the home shot must re-frame: [ShotPlan] asks
## for it at once, on the spawn or death itself, in every formation.
func is_frame_dirty() -> bool:
	return false


## The home-ease tween while it runs, else null. The scene waits for it before input opens.
func camera_ease() -> Tween:
	return null
