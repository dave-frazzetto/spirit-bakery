@tool
class_name ExitDoor
extends Node3D
## An exit door in a room's wall (SDD 4, 6): closed until its guard is beaten, then
## walking into it takes the witch to the next room. Above it floats the same node
## icon as on the old 2D map ([MapNodeView]), so the player chooses knowing what is
## ahead. A door beyond the node's next-room count is unused: it looks like wall.

const MAP_NODE_VIEW := preload("res://features/dungeon/ui/map_node_view.tscn")
## Metres the witch's centre may stand outside the trigger box and still count as inside (her own radius plus room
## to spare): the position check only rejects stale overlaps, it must not make the door harder to walk into.
const TRIGGER_SLACK := 0.6

## Index into the map node's `next` list (and its guard's door_slot).
@export var slot: int = 0
@export var door_size: Vector2 = Vector2(2.4, 2.4)
@export var closed_color: Color = Color(0.45, 0.28, 0.16)
@export var open_color: Color = Color(0.12, 0.02, 0.2)
@export var wall_color: Color = Color(0.36, 0.3, 0.38)
## Height of the icon above the ground, in metres.
@export_range(1.0, 8.0, 0.1) var icon_height: float = 3.0
## A prop door: it looks like a closed door but never opens and leads nowhere, even when the map node has no room
## for its slot (its guard stays too). For rooms that are a closed world, such as the prologue.
@export var dead_end: bool = false

var _open: bool = false
var _used: bool = true
var _destination: MapNodeData
var _body: StaticBody3D
var _panel: MeshInstance3D
var _panel_mat: StandardMaterial3D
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
	_panel = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(door_size.x, door_size.y, 0.3)
	_panel.mesh = mesh
	_panel.position = Vector3(0, door_size.y * 0.5, 0)
	_panel_mat = StandardMaterial3D.new()
	_panel.material_override = _panel_mat
	add_child(_panel, false, Node.INTERNAL_MODE_FRONT)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.22, 0.18, 0.24)
	for side: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.3, door_size.y + 0.3, 0.5)
		post.mesh = post_mesh
		post.material_override = frame_mat
		post.position = Vector3(side * (door_size.x * 0.5 + 0.15), (door_size.y + 0.3) * 0.5, 0)
		add_child(post, false, Node.INTERNAL_MODE_FRONT)
	var lintel := MeshInstance3D.new()
	var lintel_mesh := BoxMesh.new()
	lintel_mesh.size = Vector3(door_size.x + 0.6, 0.3, 0.5)
	lintel.mesh = lintel_mesh
	lintel.material_override = frame_mat
	lintel.position = Vector3(0, door_size.y + 0.15, 0)
	add_child(lintel, false, Node.INTERNAL_MODE_FRONT)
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
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport, false, Node.INTERNAL_MODE_FRONT)
	_view = MAP_NODE_VIEW.instantiate() as MapNodeView
	_viewport.add_child(_view)
	_icon = Sprite3D.new()
	_icon.texture = _viewport.get_texture()
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.shaded = false
	_icon.pixel_size = 0.011
	_icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_icon.position = Vector3(0, icon_height, 0)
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
		_view.position = Vector2(10, 6)
	_refresh()


## No next room for this slot: looks like wall and stays solid.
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


## True while [param body] stands in the open door's trigger. The physics overlap is confirmed against where the
## body really is: right after a room swap a new door's area can still report the witch at the spot she left in the
## previous room (perk rooms put their doors at the same places), which used to send her straight through.
func is_witch_inside(body: Node3D) -> bool:
	if not _open or _trigger == null or not _trigger.overlaps_body(body):
		return false
	var local: Vector3 = _trigger_col.global_transform.affine_inverse() * body.global_position
	var half: Vector3 = _trigger_box.size * 0.5 + Vector3.ONE * TRIGGER_SLACK
	return absf(local.x) <= half.x and absf(local.z) <= half.z


## The look of an open door's panel, for [method RoomWorld.warm_up_effects].
static func open_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	_light_up(mat, Color.WHITE)
	return mat


static func _light_up(mat: StandardMaterial3D, color: Color) -> void:
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.15, 0.7)
	mat.emission_energy_multiplier = 0.8


func _refresh() -> void:
	if _panel == null:
		return
	_body.set_deferred(&"collision_layer", 0 if _open else WorldLayers.SOLID)
	if not _used and not dead_end:
		_panel_mat.albedo_color = wall_color
		_panel_mat.emission_enabled = false
	elif _open:
		_light_up(_panel_mat, open_color)
	else:
		_panel_mat.albedo_color = closed_color
		_panel_mat.emission_enabled = false
	_icon.visible = _used and _destination != null and not Engine.is_editor_hint()
	if _view != null and _destination != null:
		_view.set_state(MapNodeView.State.AVAILABLE if _open else MapNodeView.State.LOCKED)
