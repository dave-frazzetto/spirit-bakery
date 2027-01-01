@tool
class_name WorldEnemy
extends Node3D
## An enemy group standing in a room (SDD 6, 7, 12): one placeholder actor per enemy
## of its [member encounter], standing together so the group is visible before the
## fight. A solid body blocks its corridor or door; a slightly larger trigger starts
## the fight when the witch walks into it. While the witch explores, the room world ticks it ([method tick_patrol]):
## it idles, strays a little round its home and, when the witch comes close and it can see her, walks after her (see
## [EnemyPatrol], numbers in [PatrolSettings]); the same trigger then starts the fight.
## Its id in the room rules is its node name (unique inside a layout).

## What it does while the witch explores. AUTO: a guard keeps its POST, an optional enemy ROAMs, a boss, a miniboss or a gate blocker
## (group `blocker`: it closes a lane) stays STILL.
enum Behavior { AUTO, STILL, ROAM, POST }

## Height of the line it looks along, in metres: a solid thing lower than this does not hide the witch.
const EYE_HEIGHT := 0.6

## The fight (authored on the enemy: a stitched room's assembler fills it from the encounter ramp).
@export var encounter: EncounterData:
	set(value):
		encounter = value
		_rebuild()
@export var role: RoomRules.Role = RoomRules.Role.OPTIONAL
## GUARD: the exit door it blocks.
@export var door_slot: int = -1
## GUARD: further exit doors it blocks too (one fight that stands before several doors: the abyss edge's two doors).
## For hand-made rooms only: a stitched room's sections (lint, assembler) know one door per guard.
@export var also_blocks: Array[int] = []
## Solid body (x, height, z) in metres: wide enough to close the corridor or door.
@export var body_size: Vector3 = Vector3(2.6, 2.0, 1.2):
	set(value):
		body_size = value
		_rebuild()
## How much further than the body the trigger reaches.
@export_range(0.05, 2.0, 0.05) var trigger_margin: float = 0.35
@export var behavior: Behavior = Behavior.AUTO
## The movement numbers (empty = the shared `data/dungeon/patrol_settings.tres`).
@export var patrol: PatrolSettings
## Distance between the actors of the group (wide enough that their combat badges, about 200 px, do not overlap when a fight is framed).
@export_range(0.3, 3.0, 0.05) var spacing: float = 1.5
## Actor block size in metres (a BOSS is drawn larger, a MINIBOSS a little).
@export var actor_size: Vector2 = Vector2(0.8, 1.0):
	set(value):
		actor_size = value
		_rebuild()

const BOSS_SCALE := 1.35
const MINIBOSS_SCALE := 1.2

var _body: StaticBody3D
var _trigger: Area3D
var _actors_root: Node3D
var _actors: Array[PlaceholderBillboard] = []
var _defeated: bool = false
var _mover: EnemyPatrol
var _shape: BoxShape3D
var _query: PhysicsShapeQueryParameters3D
var _clock: float = 0.0
var _phase: float = 0.0
## Floating ([method set_floating]): metres above the floor, and the slow bob round that height.
var _float_height: float = 0.0
var _bob_height: float = 0.0
var _bob_seconds: float = 1.0
var _bob_clock: float = 0.0


## Every exit door slot this GUARD blocks: its [member door_slot] and [member also_blocks].
func blocked_slots() -> Array[int]:
	var slots: Array[int] = [door_slot]
	for slot: int in also_blocks:
		if not slots.has(slot):
			slots.append(slot)
	return slots

func _ready() -> void:
	set_process(false)
	_rebuild()


## The slow bob of a floating group; runs only while it floats and is there.
func _process(delta: float) -> void:
	_bob_clock += delta
	# It grows from nothing, so the end of the rise runs on into it.
	var size: float = _bob_height * minf(_bob_clock / _bob_seconds, 1.0)
	for actor: PlaceholderBillboard in _actors:
		actor.position.y = _float_height + sin(_bob_clock * TAU / _bob_seconds) * size


## The group floats [param height] metres above the floor instead of standing on it, and drifts [param bob_height] metres
## up and down once in [param bob_seconds]. Its actors themselves are up there, so badges, aim and camera follow them;
## their shadows, its body and its trigger stay on the floor.
func set_floating(height: float, bob_height: float, bob_seconds: float) -> void:
	_float_height = height
	_bob_height = bob_height
	_bob_seconds = maxf(bob_seconds, 0.1)
	return_actors()


## What [member behavior] comes to for this group.
func resolved_behavior() -> Behavior:
	if behavior != Behavior.AUTO:
		return behavior
	if role == RoomRules.Role.BOSS or role == RoomRules.Role.MINIBOSS or is_in_group(&"blocker"):
		return Behavior.STILL
	return Behavior.POST if role == RoomRules.Role.GUARD else Behavior.ROAM


static var _shared_settings: PatrolSettings


func get_patrol_settings() -> PatrolSettings:
	if patrol != null:
		return patrol
	if _shared_settings == null:
		_shared_settings = load("res://data/dungeon/patrol_settings.tres") as PatrolSettings
	return _shared_settings


## One physics step of the group's life while the witch explores: the movement of [EnemyPatrol] against the room's solid
## bodies, and a bob (walking) or sway (standing) of the pictures. [param witch_at]: the witch's position.
## [param can_chase]: false while she is in grace. Does nothing for a defeated, hidden or empty group.
func tick_patrol(delta: float, witch_at: Vector3, can_chase: bool) -> void:
	if _defeated or not visible or not is_inside_tree() or encounter == null or _body == null:
		return
	var settings: PatrolSettings = get_patrol_settings()
	var kind: Behavior = resolved_behavior()
	var moving: bool = false
	if kind != Behavior.STILL:
		if _mover == null:
			var at := Vector2(global_position.x, global_position.z)
			var seed_value: int = RoomSeed.fnv1a(String(name))
			_mover = EnemyPatrol.new(settings, at, kind == Behavior.ROAM,
					settings.roam_aggro_radius if kind == Behavior.ROAM else settings.post_aggro_radius, seed_value)
		var witch_2d := Vector2(witch_at.x, witch_at.z)
		var now_at := Vector2(global_position.x, global_position.z)
		# Only a witch inside its notice range (or a chase in progress) is worth a ray.
		var near: bool = witch_2d.distance_to(now_at) <= _mover.aggro * settings.release_factor
		var sees: bool = near and _sees(witch_at)
		var now: Vector2 = _mover.step(delta, witch_2d, sees, can_chase, _is_free)
		global_position = Vector3(now.x, global_position.y, now.y)
		moving = _mover.moved > 0.0
	_phase = _phase if _phase != 0.0 else float(RoomSeed.fnv1a(String(name)) % 628) / 100.0
	_clock += delta
	if moving:
		_actors_root.position = Vector3(0.0, absf(sin(_clock * 9.0)) * settings.walk_bob, 0.0)
	else:
		_actors_root.position = Vector3(sin(_clock * 0.9 + _phase) * settings.idle_sway, \
				(sin(_clock * 2.2 + _phase) * 0.5 + 0.5) * settings.idle_sway * 0.5, 0.0)


## Puts the pictures back where the group stands (a fight is about to line them up).
func reset_pose() -> void:
	if _actors_root != null:
		_actors_root.position = Vector3.ZERO


func is_chasing() -> bool:
	return _mover != null and _mover.is_chasing()


## May the group's body stand at [param at] (ground x, z)? No solid thing (wall, closed door, another group) in the way.
func _is_free(at: Vector2) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if _shape == null:
		_shape = BoxShape3D.new()
		_shape.size = Vector3(maxf(body_size.x - 0.1, 0.1), maxf(body_size.y - 0.1, 0.1), maxf(body_size.z - 0.1, 0.1))
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = _shape
		_query.collision_mask = WorldLayers.SOLID
		_query.exclude = [_body.get_rid()]
	var query: PhysicsShapeQueryParameters3D = _query
	query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, body_size.y * 0.5, at.y))
	return space.intersect_shape(query, 1).is_empty()


## A clear line from the group to [param target] (walls, closed doors and tall decorations hide the witch).
func _sees(target: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = global_position + Vector3(0.0, EYE_HEIGHT, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, Vector3(target.x, EYE_HEIGHT, target.z), WorldLayers.SOLID, [_body.get_rid()])
	return space.intersect_ray(query).is_empty()


func get_enemy_id() -> StringName:
	return StringName(name)


func get_actors() -> Array[PlaceholderBillboard]:
	return _actors


func is_defeated() -> bool:
	return _defeated


## True while the witch stands in the trigger.
func is_touching(body: Node3D) -> bool:
	return not _defeated and _trigger != null and _trigger.monitoring and _trigger.overlaps_body(body)


## World positions of the actors' feet (for camera framing).
func get_actor_positions() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for actor: PlaceholderBillboard in _actors:
		points.append(actor.global_position)
	if points.is_empty():
		points.append(global_position)
	return points


## Won fight: the group disappears for good and its path opens.
func vanish() -> void:
	_defeated = true
	visible = false
	set_process(false)
	if _body != null:
		_body.set_deferred(&"collision_layer", 0)
	if _trigger != null:
		_trigger.set_deferred(&"monitoring", false)


## Ambush (see [method RoomWorld.set_ambush]): the group is invisible and neither blocks nor triggers
## until [method reveal].
func hide_for_ambush() -> void:
	visible = false
	set_process(false)
	if _body != null:
		_body.set_deferred(&"collision_layer", 0)
	if _trigger != null:
		_trigger.set_deferred(&"monitoring", false)


## Ends [method hide_for_ambush]: the group appears with a short pop-in ([param seconds] <= 0: at once)
## and blocks and triggers again once it has popped in.
func reveal(seconds: float) -> void:
	if _defeated or visible:
		return
	visible = true
	if seconds <= 0.0 or not is_inside_tree():
		_enable_contact()
		return
	var tween := create_tween().set_parallel()
	for actor: PlaceholderBillboard in _actors:
		actor.scale = Vector3.ONE * 0.05
		tween.tween_property(actor, ^"scale", Vector3.ONE, seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_enable_contact)


## Ends [method hide_for_ambush] another way: the group floats up out of the floor ([method PlaceholderBillboard.play_float_up])
## in [param seconds] (<= 0: it is there at once) and blocks once it is up. Awaitable.
func rise(seconds: float) -> void:
	if _defeated or visible:
		return
	if seconds <= 0.0 or not is_inside_tree():
		reveal(0.0)
		return
	visible = true
	for actor: PlaceholderBillboard in _actors:
		actor.play_float_up(seconds, _float_height)
	await get_tree().create_timer(seconds, false).timeout
	if is_inside_tree():
		_enable_contact()


func _enable_contact() -> void:
	if _defeated:
		return
	_bob_clock = 0.0
	set_process(_float_height > 0.0 and _bob_height > 0.0)
	if _body != null:
		_body.set_deferred(&"collision_layer", WorldLayers.SOLID)
	if _trigger != null:
		_trigger.set_deferred(&"monitoring", true)


## Lost fight: undo the fight movements and send the actors back to their places in the group.
func restore_look() -> void:
	for actor: PlaceholderBillboard in _actors:
		actor.restore()
	return_actors()


## Where actor [param index] stands in the group when no fight moved it (world position).
func get_home_position(index: int) -> Vector3:
	if index < 0 or index >= _actors.size():
		return global_position
	return global_transform * _home_offset(index)


## Puts every actor back at its place in the group (after a fight line-up moved them).
func return_actors() -> void:
	for i: int in _actors.size():
		_actors[i].position = _home_offset(i)


## Actor [param index]'s place in the group, relative to the group (its parent root sits at the origin).
func _home_offset(index: int) -> Vector3:
	var count: int = encounter.enemies.size() if encounter != null else 1
	var size_scale: float = get_size_scale()
	var offset: float = (index - (count - 1) * 0.5) * spacing * size_scale
	# Small depth stagger so a row of actors does not read as one wall.
	var stagger: float = 0.12 * (index % 2)
	return Vector3(0, _float_height, offset) if body_size.z > body_size.x else Vector3(offset, _float_height, stagger)


## Distance factor between this group's actors in a fight line-up (a boss is drawn larger, a miniboss a little).
func get_size_scale() -> float:
	match role:
		RoomRules.Role.BOSS:
			return BOSS_SCALE
		RoomRules.Role.MINIBOSS:
			return MINIBOSS_SCALE
	return 1.0


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _body == null:
		_body = StaticBody3D.new()
		_body.collision_layer = WorldLayers.SOLID
		_body.collision_mask = 0
		_body.add_child(CollisionShape3D.new())
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
		_trigger = Area3D.new()
		_trigger.collision_layer = 0
		_trigger.collision_mask = WorldLayers.WITCH
		_trigger.monitorable = false
		_trigger.add_child(CollisionShape3D.new())
		add_child(_trigger, false, Node.INTERNAL_MODE_FRONT)
		_actors_root = Node3D.new()
		add_child(_actors_root, false, Node.INTERNAL_MODE_FRONT)
	var body_shape := BoxShape3D.new()
	body_shape.size = body_size
	var body_col: CollisionShape3D = _body.get_child(0)
	body_col.shape = body_shape
	body_col.position = Vector3(0, body_size.y * 0.5, 0)
	var trig_shape := BoxShape3D.new()
	trig_shape.size = body_size + Vector3(trigger_margin, 0, trigger_margin) * 2.0
	var trig_col: CollisionShape3D = _trigger.get_child(0)
	trig_col.shape = trig_shape
	trig_col.position = Vector3(0, body_size.y * 0.5, 0)
	for actor: PlaceholderBillboard in _actors:
		actor.queue_free()
	_actors.clear()
	if encounter == null:
		return
	var count: int = encounter.enemies.size()
	var size_scale: float = get_size_scale()
	for i: int in count:
		var enemy: EnemyData = encounter.enemies[i]
		var actor := PlaceholderBillboard.new()
		actor.name = "Actor%d" % i
		actor.glow_proof = true
		if enemy != null:
			actor.texture = enemy.sprite
			actor.pixel_art = enemy.sprite != null
			actor.sprite_frames = enemy.sprite_frames
			actor.art_scale = enemy.sprite_scale
			actor.color = enemy.placeholder_color
			# The name is written on the placeholder block only, never on real art.
			if enemy.sprite == null and enemy.sprite_frames == null:
				actor.label_text = enemy.display_name
		actor.block_size = actor_size * size_scale
		actor.label_font_size = 46
		actor.position = _home_offset(i)
		_actors_root.add_child(actor)
		if not Engine.is_editor_hint():
			GroundShadow.attach(actor)
		_actors.append(actor)
