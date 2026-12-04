@tool
class_name WorldEnemy
extends Node3D
## An enemy group standing in a room (SDD 6, 7, 12): one placeholder actor per enemy
## of its [member encounter], standing together so the group is visible before the
## fight. A solid body blocks its corridor or door; a slightly larger trigger starts
## the fight when the witch walks into it. It never moves by itself.
## Its id in the room rules is its node name (unique inside a layout).

## The fight. The room world may replace it with a map node override (guard / optional slot).
@export var encounter: EncounterData:
	set(value):
		encounter = value
		_rebuild()
@export var role: RoomRules.Role = RoomRules.Role.OPTIONAL
## GUARD: the exit door it blocks.
@export var door_slot: int = -1
## OPTIONAL: index into MapNodeData.optional_encounters.
@export var optional_slot: int = -1
## Solid body (x, height, z) in metres: wide enough to close the corridor or door.
@export var body_size: Vector3 = Vector3(2.6, 2.0, 1.2):
	set(value):
		body_size = value
		_rebuild()
## How much further than the body the trigger reaches.
@export_range(0.05, 2.0, 0.05) var trigger_margin: float = 0.35
## Distance between the actors of the group (wide enough that their combat badges, about 200 px, do not overlap when a fight is framed).
@export_range(0.3, 3.0, 0.05) var spacing: float = 1.5
## Actor block size in metres (a BOSS is drawn larger).
@export var actor_size: Vector2 = Vector2(0.8, 1.0):
	set(value):
		actor_size = value
		_rebuild()

const BOSS_SCALE := 1.35

var _body: StaticBody3D
var _trigger: Area3D
var _actors_root: Node3D
var _actors: Array[PlaceholderBillboard] = []
var _defeated: bool = false


func _ready() -> void:
	_rebuild()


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
	if _body != null:
		_body.set_deferred(&"collision_layer", 0)
	if _trigger != null:
		_trigger.set_deferred(&"monitoring", false)


## Ambush (see [method RoomWorld.set_ambush]): the group is invisible and neither blocks nor triggers
## until [method reveal].
func hide_for_ambush() -> void:
	visible = false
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


func _enable_contact() -> void:
	if _defeated:
		return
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
	var size_scale: float = BOSS_SCALE if role == RoomRules.Role.BOSS else 1.0
	var offset: float = (index - (count - 1) * 0.5) * spacing * size_scale
	# Small depth stagger so a row of actors does not read as one wall.
	var stagger: float = 0.12 * (index % 2)
	return Vector3(0, 0, offset) if body_size.z > body_size.x else Vector3(offset, 0, stagger)


## Distance factor between this group's actors in a fight line-up (a boss is drawn larger).
func get_size_scale() -> float:
	return BOSS_SCALE if role == RoomRules.Role.BOSS else 1.0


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
	var size_scale: float = BOSS_SCALE if role == RoomRules.Role.BOSS else 1.0
	for i: int in count:
		var enemy: EnemyData = encounter.enemies[i]
		var actor := PlaceholderBillboard.new()
		actor.name = "Actor%d" % i
		if enemy != null:
			actor.texture = enemy.sprite
			actor.color = enemy.placeholder_color
			actor.label_text = enemy.display_name
		actor.block_size = actor_size * size_scale
		actor.label_font_size = 46
		actor.position = _home_offset(i)
		_actors_root.add_child(actor)
		_actors.append(actor)
