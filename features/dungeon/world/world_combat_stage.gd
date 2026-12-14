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
## Actors made for enemies spawned during the fight; freed by [method free_spawned].
var _spawned: Array[PlaceholderBillboard] = []

## The cast effects (built on the first cast, freed with the fight) and their tunables.
var cast_settings: CastSettings
var _cast_fx: CastFx3D

## Offset (metres) from the spawner's actor to the first spawn; each further spawn fans out by the same step.
var spawn_offset: Vector3 = Vector3(0.7, 0.0, 0.25)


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


func play_cast(kind: int, target_slots: Array[int], tier: int, duration: float) -> void:
	var caster: PlaceholderBillboard = get_actor(FAMILIAR)
	if caster == null:
		caster = get_actor(WITCH)
	if caster == null or duration <= 0.0:
		return
	if _cast_fx == null or not is_instance_valid(_cast_fx):
		_cast_fx = CastFx3D.new(cast_settings)
		caster.get_parent().add_child(_cast_fx)
		_cast_fx.top_level = true
	var targets: Array[PlaceholderBillboard] = []
	for slot: int in target_slots:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null and actor != caster:
			targets.append(actor)
	_cast_fx.cast(caster, get_actor(WITCH), kind, targets, tier, duration)


func play_hit(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_hit(duration)


func play_death(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_death(duration)


func add_enemy_actor(slot: int, near_slot: int, enemy: EnemyData) -> void:
	var near: PlaceholderBillboard = get_actor(near_slot)
	if near == null:
		near = get_actor(WITCH)
	if near == null or slot < 0:
		return
	var actor := PlaceholderBillboard.new()
	actor.name = "Spawn%d" % _spawned.size()
	if enemy != null:
		actor.texture = enemy.sprite
		actor.color = enemy.placeholder_color
		actor.label_text = enemy.display_name
	actor.block_size = near.block_size if near.block_size != Vector2.ZERO else Vector2(0.8, 1.0)
	actor.label_font_size = 46
	var parent: Node = near.get_parent()
	parent.add_child(actor)
	actor.position = near.position + spawn_offset * float(_spawned.size() + 1)
	_spawned.append(actor)
	while _enemies.size() <= slot:
		_enemies.append(null)
	_enemies[slot] = actor


## Removes every actor made for a spawned enemy (the fight is over).
func free_spawned() -> void:
	for actor: PlaceholderBillboard in _spawned:
		if is_instance_valid(actor):
			actor.queue_free()
	_spawned.clear()
	if _cast_fx != null and is_instance_valid(_cast_fx):
		_cast_fx.queue_free()
	_cast_fx = null
