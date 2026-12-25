class_name EdgeFog
extends Node3D
## The dark fog over a room's walls: one MultiMesh of flat sheets, no per-frame work. Rectangles are on the ground
## (x, z) in world coordinates.

const SHADER: Shader = preload("res://features/dungeon/world/edge_fog.gdshader")
## Above the floor's own overlays, so the sheets never flicker against them.
const LIFT := 0.04

var _batch: MultiMeshInstance3D
var _count: int = 0


func _init() -> void:
	top_level = true


## Replaces the fog with [param patches].
func build(patches: Array[EdgeFogPlan.Patch], settings: EdgeFogSettings, void_color: Color) -> void:
	clear()
	if patches.is_empty() or settings == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = patches.size()
	for slot: int in patches.size():
		var patch: EdgeFogPlan.Patch = patches[slot]
		var centre: Vector2 = patch.cover.get_center()
		var offset: Vector2 = patch.core.get_center() - centre
		var basis := Basis.from_scale(Vector3(patch.cover.size.x, 1.0, patch.cover.size.y))
		multi.set_instance_transform(slot, Transform3D(basis, Vector3(centre.x, LIFT, centre.y)))
		multi.set_instance_custom_data(slot, Color(patch.core.size.x * 0.5, patch.core.size.y * 0.5, offset.x, offset.y))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	# Under every other see-through thing (dust, wards, names): the fog lies on the ground.
	material.render_priority = -1
	material.set_shader_parameter(&"void_color", void_color)
	material.set_shader_parameter(&"density", settings.density)
	material.set_shader_parameter(&"reach", settings.feather)
	material.set_shader_parameter(&"wisp_amount", settings.wisp_amount)
	material.set_shader_parameter(&"wisp_metres", settings.wisp_metres)
	material.set_shader_parameter(&"drift_speed", settings.drift_speed)
	_batch = MultiMeshInstance3D.new()
	_batch.name = &"Sheets"
	_batch.multimesh = multi
	_batch.material_override = material
	_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_batch)
	_count = patches.size()


func clear() -> void:
	if _batch != null:
		_batch.free()
		_batch = null
	_count = 0


## How many walls the fog covers.
func patch_count() -> int:
	return _count
