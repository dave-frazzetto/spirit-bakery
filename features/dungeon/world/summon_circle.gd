class_name SummonCircle
extends MeshInstance3D
## The dark circle that opens on the floor under the pentagram when the boss is summoned: a flat drawing of hard steps,
## its frames shown one after another ([BossSummonSettings]). Nothing to see until [method open].

const PIXELS_PER_METRE := 32.0
## Over the floor, its overlays and the ground shadows (0.02), under the pentagram's lines (0.03).
const HEIGHT := 0.025

var _settings: BossSummonSettings
var _material: StandardMaterial3D
var _tween: Tween
## Seconds it has been fully open; below 0: it is not.
var _open_for: float = -1.0


func _init(settings: BossSummonSettings) -> void:
	name = &"SummonCircle"
	_settings = settings
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	if settings.circle != null:
		plane.size = Vector2.ONE * settings.circle.get_height() / PIXELS_PER_METRE
	mesh = plane
	_material = _make_material(settings)
	material_override = _material
	visible = false


func _process(delta: float) -> void:
	if _open_for < 0.0:
		return
	_open_for += delta
	_show_frame(_settings.grow_frames + int(_open_for / _settings.live_frame_seconds) % _settings.live_frames)


## Opens at [param at] on the floor.
func open(at: Vector3) -> void:
	_stop()
	global_position = Vector3(at.x, HEIGHT, at.z)
	visible = true
	_show_frame(0)
	_tween = create_tween()
	_tween.tween_method(_grow, 0.0, 1.0, _settings.circle_seconds)
	_tween.tween_callback(func() -> void: _open_for = 0.0)


## Closes the way it opened, and is gone.
func close() -> void:
	if not visible:
		return
	_stop()
	_tween = create_tween()
	_tween.tween_method(_grow, 1.0, 0.0, _settings.circle_close_seconds)
	_tween.tween_callback(vanish)


func vanish() -> void:
	_stop()
	visible = false


func is_open() -> bool:
	return visible


## Draws one of its material under [param holder], so its shader is compiled ahead of play. Returns the materials to keep.
static func warm_up(settings: BossSummonSettings, holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.2
	var drawn := MeshInstance3D.new()
	drawn.mesh = quad
	drawn.material_override = _make_material(settings)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(drawn)
	drawn.global_transform = Transform3D(facing, at)
	return [drawn.material_override]


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_open_for = -1.0


func _grow(share: float) -> void:
	_show_frame(mini(int(share * _settings.grow_frames), _settings.grow_frames - 1))


func _show_frame(frame: int) -> void:
	_material.uv1_offset.x = float(frame) / _frame_count(_settings)


static func _frame_count(settings: BossSummonSettings) -> int:
	return settings.grow_frames + settings.live_frames


static func _make_material(settings: BossSummonSettings) -> StandardMaterial3D:
	var material: StandardMaterial3D = SceneryLook.flat_material(settings.circle)
	material.vertex_color_use_as_albedo = false
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.uv1_scale.x = 1.0 / _frame_count(settings)
	return material
