@tool
class_name FindPiece
extends Node3D
## One drawing of a walk-in find ([WalkInFind]): a flat piece standing on this node, leaning like all the dungeon's
## scenery. Its mesh is an internal child, so the scene saves only the node and its [member art].

@export var art: SceneryArt:
	set(value):
		art = value
		if is_node_ready():
			_build()

## Off for a drawing that lies on or against another of the same find, whose one ground shadow serves both.
@export var casts_shadow: bool = true

var _mesh: MeshInstance3D
var _infection: int = InfectionPick.CLEAN
var _brightness: float = 1.0


func _ready() -> void:
	_build()


## Shows the drawing at [param infection] ([InfectionPick]) and the room's [param brightness].
func dress(infection: int, brightness: float) -> void:
	_infection = infection
	_brightness = brightness
	_build()
	SceneryLook.set_brightness(self, brightness)


## The width its ground shadow takes, in metres.
func get_shadow_width() -> float:
	return art.size_metres().x if art != null else 0.0


## How far behind its foot the middle of that shadow lies, in metres.
func get_shadow_back() -> float:
	return art.shadow_back_metres() if art != null else 0.0


func _build() -> void:
	if _mesh != null:
		_mesh.free()
		_mesh = null
	if art == null:
		return
	_mesh = MeshInstance3D.new()
	_mesh.mesh = SceneryLook.quad(art.size_metres())
	var material: StandardMaterial3D = SceneryLook.flat_material(SceneryLook.texture_of(art, _infection))
	material.vertex_color_use_as_albedo = false
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mesh.material_override = material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not Engine.is_editor_hint():
		_mesh.basis = SceneryLook.lean_basis()
	add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		var eyes: MeshInstance3D = ParasiteEyes.for_drawing(art, _infection, ParasiteEyes.as_light(_brightness))
		if eyes != null:
			_mesh.add_child(eyes)
