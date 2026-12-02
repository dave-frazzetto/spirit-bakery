@tool
class_name Pentagram
extends Node3D
## The final room's teleport pentagram on the floor (SDD 11): dim while the boss
## lives, glowing once it is beaten; stepping on it then ends the run.

@export_range(0.5, 6.0, 0.1) var radius: float = 1.8
@export var dormant_color: Color = Color(0.35, 0.08, 0.12)
@export var active_color: Color = Color(1.0, 0.25, 0.35)

var _active: bool = false
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _trigger: Area3D
var _label: Label3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	_mesh.mesh = plane
	_mesh.position = Vector3(0, 0.03, 0)
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = ImageTexture.create_from_image(PlaceholderPainter.paint_pentagram(256, Color.WHITE))
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = WorldLayers.WITCH
	_trigger.monitorable = false
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.7
	cyl.height = 2.0
	col.shape = cyl
	col.position = Vector3(0, 1.0, 0)
	_trigger.add_child(col)
	add_child(_trigger, false, Node.INTERNAL_MODE_FRONT)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.005
	_label.outline_size = 10
	_label.position = Vector3(0, 0.4, radius + 0.3)
	add_child(_label, false, Node.INTERNAL_MODE_FRONT)
	_refresh()


func set_active(active: bool) -> void:
	_active = active
	_refresh()


func is_active() -> bool:
	return _active


func is_witch_inside(body: Node3D) -> bool:
	return _active and _trigger != null and _trigger.overlaps_body(body)


func _refresh() -> void:
	if _mat == null:
		return
	_mat.albedo_color = active_color if _active else dormant_color
	_label.text = "pentagram: home" if _active else "pentagram (guarded)"
