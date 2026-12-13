class_name WorldCombatStage
extends CombatStage
## The combat stage of a dungeon room (SDD 7): the overlay's badges sit above the
## real actors standing in the world, and attacks, hits and deaths are played by
## the actors' placeholder sprites. Built by [method RoomWorld.make_combat_stage].

## Metres above an actor's drawn top where its badges are anchored.
var anchor_above: float = 0.2
## Every actor's badges (health, block, statuses, enemy intents) hang below its feet, on the ground, so the
## witch's never cover the enemies she faces and both sides read the same way.
var badges_below: bool = true
## Metres below the feet (towards the camera) where the hanging badges start.
var anchor_below_feet: float = 0.1

var _camera: Camera3D
var _witch: PlaceholderBillboard
var _familiar: PlaceholderBillboard
var _enemies: Array[PlaceholderBillboard] = []


func _init(camera: Camera3D, witch: PlaceholderBillboard, familiar: PlaceholderBillboard,
		enemies: Array[PlaceholderBillboard]) -> void:
	_camera = camera
	_witch = witch
	_familiar = familiar
	_enemies = enemies.duplicate()


## The actor in [param slot], or null.
func get_actor(slot: int) -> PlaceholderBillboard:
	var actor: PlaceholderBillboard = null
	if slot == WITCH:
		actor = _witch
	elif slot == FAMILIAR:
		actor = _familiar
	elif slot >= 0 and slot < _enemies.size():
		actor = _enemies[slot]
	if actor == null or not is_instance_valid(actor) or not actor.is_inside_tree():
		return null
	return actor


func get_screen_anchor(slot: int) -> Vector2:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var point: Vector3 = actor.get_top_global(anchor_above)
	if is_anchor_below(slot):
		# Just in front of the feet: on screen that is just under the actor.
		point = actor.global_position + Vector3(0, 0, anchor_below_feet)
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


func is_anchor_below(slot: int) -> bool:
	return badges_below


func play_lunge(slot: int, target_slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null:
		return
	var target: PlaceholderBillboard = get_actor(target_slot) if target_slot != slot else null
	actor.play_lunge(target.global_position if target != null else null, duration)


func play_hit(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_hit(duration)


func play_death(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_death(duration)
