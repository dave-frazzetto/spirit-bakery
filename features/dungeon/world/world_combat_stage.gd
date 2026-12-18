class_name WorldCombatStage
extends CombatStage
## The combat stage of a dungeon room (SDD 7): the overlay's badges sit above the
## real actors standing in the world, and attacks, hits and deaths are played by
## the actors' placeholder sprites. Built by [method RoomWorld.make_combat_stage].

## Metres above an actor's drawn top where its badges are anchored.
var anchor_above: float = 0.2
## Enemy badges (health, block, statuses, intents) stand above their heads (the depth formation, where the party
## stands south of them). Off: every badge hangs below its feet, as in the flat row. The witch's and Obi's always
## hang below their feet, on the ground, so they never cover the enemies she faces.
var enemy_badges_above: bool = false
## Metres below the feet (towards the camera) where the hanging badges start.
var below_feet_offset: float = 0.1

## Where a spawned enemy may stand (world positions, preference order; empty: the old fan next to its spawner),
## the z splitting the front row from the back row, the closest a place may be to a living enemy, and how far
## sideways from a living enemy of the other row. [member place_ok] (Callable(Vector3) -> bool) vets the floor.
var spawn_places: Array[Vector3] = []
## Metres the badges of back-row enemies (z behind [member spawn_row_split_z]) are lifted; 0 = none.
var back_row_badge_lift: float = 0.0
var spawn_row_split_z: float = 0.0
var spawn_min_gap: float = 0.9
var spawn_min_side: float = 0.0
var place_ok: Callable

## The fight camera rig (shots and kicks, SDD 9); null: no shots.
var rig: FightCameraRig
## The fight is staged in depth (a home shot exists); false in the flat row, which only kicks.
var depth: bool = false
var mirrored: bool = false
var _frame_dirty: bool = false
var _rig_connected: bool = false

var _camera: Camera3D
var _witch: PlaceholderBillboard
var _familiar: PlaceholderBillboard
var _enemies: Array[PlaceholderBillboard] = []
## Actors made for enemies spawned during the fight; freed by [method free_spawned].
var _spawned: Array[PlaceholderBillboard] = []
## Slots of enemies that died (their place is free again).
var _dead: Dictionary[int, bool] = {}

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
	var lift: float = back_row_badge_lift if actor.global_position.z < spawn_row_split_z else 0.0
	var point: Vector3 = actor.get_top_global(anchor_above + lift)
	if is_anchor_below(slot):
		# Just in front of the feet (towards the camera): on screen that is just under the actor.
		point = actor.global_position + _ground_towards_camera() * below_feet_offset
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


## The middle of the actor's body on the screen: where a card flight lands.
func get_screen_point(slot: int) -> Vector2:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var point: Vector3 = actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


func is_anchor_below(slot: int) -> bool:
	return slot < 0 or not enemy_badges_above


## The unit direction on the ground from the actors to the camera (+z for a camera without yaw).
func _ground_towards_camera() -> Vector3:
	var back: Vector3 = _camera.global_basis.z
	back.y = 0.0
	return back.normalized() if back.length() > 0.001 else Vector3(0, 0, 1)


func play_lunge(slot: int, target_slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null:
		return
	var target: PlaceholderBillboard = get_actor(target_slot) if target_slot != slot else null
	actor.play_lunge(target.global_position if target != null else null, duration)


func play_cast(kind: int, target_slots: Array[int], tier: int, duration: float, landing_delay: float = 0.0) -> void:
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
	_cast_fx.cast(caster, get_actor(WITCH), kind, targets, tier, duration, landing_delay)


func play_hit(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_hit(duration)


func play_death(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_death(duration)
		if slot >= 0:
			_dead[slot] = true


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
	var place: int = _free_place_index()
	if place >= 0:
		# World position: the actor's parent is the enemy group's node, not the world. Nobody else moves.
		actor.global_position = Vector3(spawn_places[place].x, near.global_position.y, spawn_places[place].z)
	else:
		actor.position = near.position + spawn_offset * float(_spawned.size() + 1)
	_spawned.append(actor)
	while _enemies.size() <= slot:
		_enemies.append(null)
	_enemies[slot] = actor
	_frame_dirty = true


## Index into [member spawn_places] of the first place the floor allows that no living enemy stands on or just
## in front of / behind, or -1 (no places, or none free).
func _free_place_index() -> int:
	if spawn_places.is_empty():
		return -1
	var living: Array[Vector3] = []
	for slot: int in _enemies.size():
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null and not _dead.has(slot):
			living.append(actor.global_position)
	var usable: Array[int] = []
	var candidates: Array[Vector3] = []
	for i: int in spawn_places.size():
		if place_ok.is_valid() and not (place_ok.call(spawn_places[i]) as bool):
			continue
		usable.append(i)
		candidates.append(spawn_places[i])
	var pick: int = FightFormation.first_free_place(candidates, living, spawn_min_gap, spawn_row_split_z, spawn_min_side)
	return usable[pick] if pick >= 0 else -1


#region Camera shots
func get_shot_settings() -> FightCameraSettings:
	return rig.get_settings() if rig != null else null


func is_depth_staged() -> bool:
	return depth


func is_frame_dirty() -> bool:
	return _frame_dirty


func camera_ease() -> Tween:
	return rig.ease_tween() if rig != null else null


func play_shot(shot: int, slot: int, intensity: float, duration: float) -> void:
	if rig == null:
		return
	_connect_rig()
	match shot:
		Shot.ENEMY_ACT:
			if not depth or not rig.is_active():
				return
			var actor: PlaceholderBillboard = get_actor(slot)
			if actor == null:
				return
			var chest: Vector3 = actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)
			rig.push_in(chest, intensity, duration, _party_points())
		Shot.KICK:
			rig.kick(intensity, duration)
		Shot.HOME:
			if not depth or not rig.is_active():
				return
			rig.ease_home(duration, living_frame_points() if _frame_dirty else ([] as Array[Vector3]), mirrored)
			_frame_dirty = false


func clear_shots() -> void:
	if rig == null:
		return
	rig.clear_kick()
	if rig.is_active():
		rig.ease_home(0.0)


func _connect_rig() -> void:
	if not _rig_connected:
		_rig_connected = true
		rig.eased_home.connect(func() -> void: eased_home.emit())


## Feet and heads of the witch and Obi: they must stay in the frame whatever the push-in does.
func _party_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for slot: int in [WITCH, FAMILIAR]:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null:
			points.append(actor.global_position)
			points.append(actor.get_top_global())
	return points


## Feet and heads of the witch, Obi and every living enemy (spawned ones too) where they stand now; a back-row
## enemy also gets the lifted head point where its badge hangs. The re-framed home shot of a spawn.
func living_frame_points() -> Array[Vector3]:
	var points: Array[Vector3] = _party_points()
	for slot: int in _enemies.size():
		if _dead.has(slot):
			continue
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor == null:
			continue
		var head: Vector3 = actor.get_top_global()
		points.append(actor.global_position)
		points.append(head)
		if back_row_badge_lift > 0.0 and actor.global_position.z < spawn_row_split_z:
			points.append(head + Vector3(0, back_row_badge_lift, 0))
	return points
#endregion


## Removes every actor made for a spawned enemy (the fight is over).
func free_spawned() -> void:
	_frame_dirty = false
	for actor: PlaceholderBillboard in _spawned:
		if is_instance_valid(actor):
			actor.queue_free()
	_spawned.clear()
	if _cast_fx != null and is_instance_valid(_cast_fx):
		_cast_fx.queue_free()
	_cast_fx = null
