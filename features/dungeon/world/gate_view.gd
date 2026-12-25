@tool
class_name GateView
extends Node3D
## The drawn gate of an [ExitDoor]: the closed and the open drawing of one view of a [GateSet], standing on the ground
## and leaning toward the camera however the door itself is turned. A placeholder drawing carries its name.

var _view: GateSide.View = GateSide.View.FRONT
var _closed: MeshInstance3D
var _open: MeshInstance3D


## Builds the two drawings for a door facing [param facing]. Call once, inside the tree.
func setup(gates: GateSet, facing: Vector3) -> void:
	if _closed != null or gates == null:
		return
	_view = GateSide.view_of(facing)
	var mirrored: bool = GateSide.is_mirrored(facing)
	_closed = _drawing(gates.art(_view, false), mirrored)
	_open = _drawing(gates.art(_view, true), mirrored)
	_open.visible = false
	var parent := get_parent() as Node3D
	var at: Vector3 = parent.global_position if parent != null else Vector3.ZERO
	if _view == GateSide.View.SIDE:
		at += Vector3(0, 0, gates.side_foot_offset)
	# Set in world space: the door is turned into its wall, the drawing still faces the camera.
	global_transform = Transform3D(SceneryLook.lean_basis(), at)


func show_state(open: bool) -> void:
	if _closed == null:
		return
	_closed.visible = not open
	_open.visible = open


## The [enum GateSide.View] the gate was built for.
func get_view() -> int:
	return _view


func _drawing(art: SceneryArt, mirrored: bool) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var size: Vector2 = art.size_metres()
	mesh.mesh = SceneryLook.quad(size)
	var mat: ShaderMaterial = SceneryLook.material(art)
	mat.set_shader_parameter(&"flip", mirrored)
	# Lets a fight fade the gate like any prop (see FightFader).
	mat.set_meta(FightFader.FADE_STAND_IN_META, SceneryLook.fade_stand_in(art, mirrored))
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if art.is_placeholder():
		var label: Label3D = SceneryLook.label(art.display_name, size.x)
		label.position = Vector3(0, size.y * 0.32, 0.02)
		mesh.add_child(label)
	add_child(mesh)
	return mesh
