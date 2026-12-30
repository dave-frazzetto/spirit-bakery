@tool
class_name GateView
extends Node3D
## The drawn gate of an [ExitDoor]: the closed and the open drawing of a [GateSet], standing on the ground and leaning
## toward the camera. Every door faces the camera, so there is one view. A placeholder drawing carries its name. It is
## built clean; [method set_infection] shows the parasite once the room knows its share.

var _set: GateSet
var _closed: MeshInstance3D
var _open: MeshInstance3D


## Builds the two drawings. Call once.
func setup(gates: GateSet) -> void:
	if _closed != null or gates == null:
		return
	_set = gates
	_closed = _drawing(gates.front_closed)
	_open = _drawing(gates.front_open)
	_open.position.x = float(gates.open_shift_px) / SceneryArt.PIXELS_PER_METRE
	_open.visible = false
	if gates.open_glow != null:
		# Under the open drawing, so it comes and goes with it.
		var glow := GlowSprite.new()
		glow.name = &"Glow"
		glow.look = gates.open_glow
		glow.height = gates.front_open.size_metres().y * 0.5
		glow.lean = SceneryLook.LEAN
		# Round the opening, not round the shifted drawing.
		glow.position.x = -_open.position.x
		_open.add_child(glow)
	basis = SceneryLook.lean_basis()


func show_state(open: bool) -> void:
	if _closed == null:
		return
	_closed.visible = not open
	_open.visible = open


## Shows both drawings at [param infection] ([InfectionPick]).
func set_infection(infection: int) -> void:
	if _closed == null:
		return
	_show_art(_closed, _set.front_closed, infection)
	_show_art(_open, _set.front_open, infection)


static func _show_art(mesh: MeshInstance3D, art: SceneryArt, infection: int) -> void:
	var texture: Texture2D = SceneryLook.texture_of(art, infection)
	var mat := mesh.material_override as ShaderMaterial
	mat.set_shader_parameter(&"art", texture)
	(mat.get_meta(FightFader.FADE_STAND_IN_META) as StandardMaterial3D).albedo_texture = texture
	var last: Node = mesh.get_node_or_null(NodePath(ParasiteEyes.NODE_NAME))
	if last != null:
		last.free()
	var brightness: Variant = mat.get_shader_parameter(&"brightness")
	var eyes: MeshInstance3D = ParasiteEyes.for_drawing(art, infection, float(brightness) if brightness != null else 1.0)
	if eyes != null:
		# Its own material: the boss room's dark is set on every gate's.
		eyes.material_override = eyes.material_override.duplicate() as Material
		mesh.add_child(eyes)


func _drawing(art: SceneryArt) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var size: Vector2 = art.size_metres()
	mesh.mesh = SceneryLook.quad(size)
	var mat: ShaderMaterial = SceneryLook.material(art)
	# Lets a fight fade the gate like any prop (see FightFader).
	mat.set_meta(FightFader.FADE_STAND_IN_META, SceneryLook.fade_stand_in(art))
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if art.is_placeholder():
		var label: Label3D = SceneryLook.label(art.display_name, size.x)
		# Above the gate: the next room's icon sits in the opening.
		label.position = Vector3(0, size.y + 0.2, 0.02)
		mesh.add_child(label)
	add_child(mesh)
	return mesh
