@tool
class_name ExitDoor
extends Node3D
## An exit door in a room's far (north) wall, not rotated so it faces the camera (ADR
## dungeon-doors-stand-on-the-far-wall-and-face-the-camera): a freestanding gate ([GateView]), closed until its guard is beaten, then
## walking into it takes the witch to the next room. In its opening sits the same node
## icon as on the map ([MapNodeView]) on a dark plate, so the player chooses knowing what is
## ahead. A door beyond the node's next-room count is unused: it draws nothing (the room lays its edge fog over its
## [method plug_rect]) and stays solid.

const MAP_NODE_VIEW := preload("res://features/dungeon/ui/map_node_view.tscn")
const DEFAULT_GATE_SET := preload("res://data/dungeon/scenery/gates/forest_gates.tres")
## Metres the icon is pulled from the leaning gate towards the camera (along its view, so it does not move on screen):
## enough for its top not to sink into the drawing.
const ICON_PULL := 0.35
## Metres the witch's centre may stand outside the trigger box and still count as inside (her own radius plus room
## to spare): the position check only rejects stale overlaps, it must not make the door harder to walk into.
const TRIGGER_SLACK := 0.6
## Where the icon's picture stands in its viewport.
const ICON_AT := Vector2(10, 6)

## Index into the map node's `next` list (and its guard's door_slot).
@export var slot: int = 0
@export var door_size: Vector2 = Vector2(2.4, 2.4)
## The gate's drawings; empty: [RoomWorld] sets the biome's before the door enters the tree (a door on its own: the
## default set).
@export var gate_set: GateSet
## Height of the icon's middle up the gate's drawing, in metres: the upper part of the opening, clear of a guard's head.
@export_range(0.2, 4.0, 0.05) var icon_height: float = 1.2
## Metres across the icon's picture.
@export_range(0.4, 2.0, 0.05) var icon_width: float = 0.6
## Colours of the icon while the gate is closed.
@export var closed_icon_tint: Color = Color(0.74, 0.74, 0.8)
## A prop door: it looks like a closed door but never opens and leads nowhere, even when the map node has no room
## for its slot (its guard stays too). For rooms that are a closed world, such as the prologue.
@export var dead_end: bool = false

var _open: bool = false
var _used: bool = true
var _destination: MapNodeData
var _body: StaticBody3D
var _gate: GateView
var _trigger: Area3D
var _trigger_box: BoxShape3D
var _trigger_col: CollisionShape3D
var _viewport: SubViewport
var _view: MapNodeView
var _icon: Sprite3D


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = WorldLayers.SOLID
	_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door_size.x, 2.0, 0.6)
	col.shape = box
	col.position = Vector3(0, 1.0, 0)
	_body.add_child(col)
	add_child(_body, false, Node.INTERNAL_MODE_FRONT)
	_gate = GateView.new()
	add_child(_gate, false, Node.INTERNAL_MODE_FRONT)
	var gates: GateSet = gate_set if gate_set != null else DEFAULT_GATE_SET as GateSet
	_gate.setup(gates)
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = WorldLayers.WITCH
	_trigger.monitorable = false
	_trigger_col = CollisionShape3D.new()
	_trigger_box = BoxShape3D.new()
	_trigger_box.size = Vector3(door_size.x, 2.0, 1.4)
	_trigger_col.shape = _trigger_box
	_trigger_col.position = Vector3(0, 1.0, 0.4)
	_trigger.add_child(_trigger_col)
	add_child(_trigger, false, Node.INTERNAL_MODE_FRONT)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(150, 190)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	# Drawn only when the icon changes (see _refresh).
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport, false, Node.INTERNAL_MODE_FRONT)
	_view = MAP_NODE_VIEW.instantiate() as MapNodeView
	_viewport.add_child(_view)
	_view.set_as_door_icon(gates.icon_backing)
	_icon = Sprite3D.new()
	_icon.texture = _viewport.get_texture()
	_icon.shaded = false
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_icon.pixel_size = icon_width / _view.custom_minimum_size.x
	_icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# The picture's middle, not the texture's (the viewport has spare room below it), is the icon's place.
	_icon.offset = Vector2(0, ICON_AT.y + _view.custom_minimum_size.y * 0.5 - _viewport.size.y * 0.5)
	# Faces the camera by its own turn (the camera has no yaw), not as a billboard, so the glow shield lies on it.
	var pitch: float = deg_to_rad(CameraSettings.load_default().pitch_degrees)
	_icon.basis = Basis(Vector3.RIGHT, -pitch)
	_icon.position = SceneryLook.lean_basis() * Vector3(0, icon_height, 0) + Vector3(0, sin(pitch), cos(pitch)) * ICON_PULL
	# The open gate's glow never washes it out.
	_icon.material_overlay = GlowSprite.shield_material(_icon.texture)
	# The icon leaves for a fight like the decorations: its plate sits where the badges are read. The gate stays.
	_icon.add_to_group(FightFader.DECOR_GROUP)
	add_child(_icon, false, Node.INTERNAL_MODE_FRONT)
	if Engine.is_editor_hint():
		_icon.visible = false
	_refresh()


## Leads to [param node]: shows its icon. The door starts closed.
func set_destination(node: MapNodeData) -> void:
	if dead_end:
		# A prop door leads nowhere, whatever the map says.
		set_unused()
		return
	_used = true
	_destination = node
	if _view != null and node != null:
		_view.setup(node)
		_view.position = ICON_AT
	_refresh()


## No next room for this slot: no gate is drawn and it stays solid.
func set_unused() -> void:
	_used = false
	_open = false
	_refresh()


func set_open(open: bool) -> void:
	_open = open and _used
	_refresh()


func is_open() -> bool:
	return _open


func is_used() -> bool:
	return _used


func get_destination() -> MapNodeData:
	return _destination


## True when the door shows a gate: it leads somewhere or is a prop door.
func has_gate() -> bool:
	return _used or dead_end


func get_gate_view() -> Node3D:
	return _gate


## World x/z rectangle of the closed opening, gate posts included. Call inside the tree.
func plug_rect() -> Rect2:
	var half := Vector2((door_size.x + 0.6) * 0.5, 0.25)
	var frame: Transform3D = global_transform
	var first: Vector3 = frame * Vector3(-half.x, 0, -half.y)
	var rect := Rect2(Vector2(first.x, first.z), Vector2.ZERO)
	for corner: Vector2 in [Vector2(half.x, -half.y), Vector2(-half.x, half.y), half]:
		var at: Vector3 = frame * Vector3(corner.x, 0, corner.y)
		rect = rect.expand(Vector2(at.x, at.z))
	return rect


## True while [param body] stands in the open door's trigger. The physics overlap is confirmed against where the
## body really is: right after a room swap a new door's area can still report the witch at the spot she left in the
## previous room (perk rooms put their doors at the same places), which used to send her straight through.
func is_witch_inside(body: Node3D) -> bool:
	if not _open or _trigger == null or not _trigger.overlaps_body(body):
		return false
	var local: Vector3 = _trigger_col.global_transform.affine_inverse() * body.global_position
	var half: Vector3 = _trigger_box.size * 0.5 + Vector3.ONE * TRIGGER_SLACK
	return absf(local.x) <= half.x and absf(local.z) <= half.z


func _refresh() -> void:
	if _gate == null:
		return
	_body.set_deferred(&"collision_layer", 0 if _open else WorldLayers.SOLID)
	_gate.visible = has_gate()
	_gate.show_state(_open)
	_icon.visible = _used and _destination != null and not Engine.is_editor_hint()
	if _view != null and _destination != null:
		_view.set_state(MapNodeView.State.AVAILABLE if _open else MapNodeView.State.LOCKED)
		# While closed: darker and without its plate, so the gate's drawing shows round it.
		var plate := _view.get_node_or_null(^"Backing") as CanvasItem
		if plate != null:
			plate.visible = _open
		if not _open:
			_view.modulate = closed_icon_tint
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if _icon.visible else SubViewport.UPDATE_DISABLED
