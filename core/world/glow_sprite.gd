@tool
class_name GlowSprite
extends Node3D
## The glow of a bright thing, made of flat pixel sprites and no light (ADR
## glows-are-stepped-additive-sprites-that-skip-shielded-drawings): a halo facing the camera, that brightens what is
## behind it, and an optional pool on the floor. Everything about its look is the [GlowLook].
## Put it at the foot of the thing. Under a [PlaceholderBillboard] it shields it ([member PlaceholderBillboard.glow_proof]),
## so the halo shines round the drawing and never washes it out; characters are shielded the same way.

## Height of the pool over the ground: above the floor's own overlays and the pentagram, below the edge fog.
const POOL_LIFT := 0.035
## The halo's lowest row stays this far above the ground.
const HALO_CLEARANCE := 0.06
## The mark of glow_shield.gdshader in the stencil buffer.
const SHIELD_MARK := 1
## Shields are drawn before every other see-through thing, pools before the edge fog (-1), halos after it.
const SHIELD_PRIORITY := -100
const POOL_PRIORITY := -2
const SHIELD_SHADER: Shader = preload("res://core/world/glow_shield.gdshader")

@export var look: GlowLook:
	set(value):
		look = value
		_rebuild()
## Height of the halo's middle above the ground, along the drawing (which leans back by [member lean]).
@export_range(0.0, 5.0, 0.05) var height: float = 0.8
## Lean of the drawing it belongs to, a share of the camera's pitch ([member PlaceholderBillboard.lean]).
@export_range(0.0, 1.0, 0.05) var lean: float = 0.6
## Off = no glow (a spent campfire).
@export var lit: bool = true:
	set(value):
		lit = value
		_show()

var _halo: MeshInstance3D
var _pool: MeshInstance3D
var _materials: Array[StandardMaterial3D] = []
var _time: float = 0.0
var _hold: float = 0.0
## What it was last placed for ([method _place]): the camera, itself, [member height] and [member lean] (INF: place it again).
var _seen_camera: Transform3D
var _seen_own: Transform3D
var _seen_shape: Vector2 = Vector2.INF
## Its own generator: the game's seeded randomness is untouched.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var thing := get_parent() as PlaceholderBillboard
	if thing != null:
		thing.glow_proof = true
	_rng.randomize()
	_rebuild()


func _process(delta: float) -> void:
	if look == null or not is_visible_in_tree():
		return
	_time += delta
	match look.motion:
		GlowLook.Motion.FLICKER:
			_hold -= delta
			if _hold <= 0.0:
				_hold = look.seconds * _rng.randf_range(0.5, 1.5)
				_show_frame(_rng.randi_range(0, look.frames - 1))
		GlowLook.Motion.PULSE:
			_show_frame(look.pulse_frame(_time))
	_place()


func _rebuild() -> void:
	if not is_node_ready():
		return
	for mesh: MeshInstance3D in [_halo, _pool]:
		if mesh != null:
			mesh.free()
	_halo = null
	_pool = null
	_materials.clear()
	_seen_shape = Vector2.INF
	if look == null:
		return
	if look.halo != null:
		_halo = _sheet(look.halo, PlaneMesh.FACE_Z, 0)
	if look.pool != null and look.show_pool:
		_pool = _sheet(look.pool, PlaneMesh.FACE_Y, POOL_PRIORITY)
	# Things of one kind never breathe in step.
	_time = _rng.randf() * look.seconds
	_hold = 0.0
	_show_frame(0)
	_show()


func _show() -> void:
	set_process(lit)
	for mesh: MeshInstance3D in [_halo, _pool]:
		if mesh != null:
			mesh.visible = lit
	if lit and look != null and is_inside_tree():
		_place()


func _sheet(strip: Texture2D, facing: PlaneMesh.Orientation, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = look.size_metres(strip)
	quad.orientation = facing
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _material(strip, look.frames, look.strength, priority)
	mesh.material_override = mat
	_materials.append(mat)
	add_child(mesh, false, Node.INTERNAL_MODE_FRONT)
	return mesh


## A plain material, not a shader, so a [FightFader] can fade a glow with its thing.
static func _material(strip: Texture2D, frame_count: int, strength: float, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL
	mat.stencil_reference = SHIELD_MARK
	mat.albedo_texture = strip
	mat.albedo_color = Color(1.0, 1.0, 1.0, strength)
	mat.uv1_scale = Vector3(1.0 / maxi(frame_count, 1), 1.0, 1.0)
	mat.render_priority = priority
	return mat


func _show_frame(frame: int) -> void:
	var offset := Vector3(frame / float(maxi(look.frames, 1)), 0.0, 0.0)
	for mat: StandardMaterial3D in _materials:
		if mat.uv1_offset != offset:
			mat.uv1_offset = offset


## The pool lies under the thing. The halo is moved from its thing straight towards the camera, and made smaller to
## match, until its lowest row is above the ground: it looks the same on screen and the floor does not cut it off.
## Does nothing while neither it nor the camera has moved since the last time.
func _place() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var shape := Vector2(height, lean)
	if camera != null and shape == _seen_shape and camera.global_transform == _seen_camera and global_transform == _seen_own:
		return
	_seen_shape = shape if camera != null else Vector2.INF
	_seen_camera = camera.global_transform if camera != null else Transform3D.IDENTITY
	_seen_own = global_transform
	if _pool != null:
		_pool.global_transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * POOL_LIFT)
	if _halo == null:
		return
	var facing: Basis = camera.global_basis.orthonormalized() if camera != null \
			else Basis(Vector3.RIGHT, -deg_to_rad(CameraSettings.load_default().pitch_degrees))
	var euler: Vector3 = facing.get_euler(EULER_ORDER_YXZ)
	var upright := Basis(Vector3.UP, euler.y) * Basis(Vector3.RIGHT, euler.x * lean)
	var middle: Vector3 = global_position + upright * Vector3(0.0, height, 0.0)
	var nearer: float = 0.0
	if camera != null:
		var ground: float = global_position.y
		var lowest: float = middle.y - ground - look.size_metres(look.halo).y * 0.5 * facing.y.y
		var eye: float = camera.global_position.y - ground
		if lowest < HALO_CLEARANCE and eye > HALO_CLEARANCE:
			nearer = minf((HALO_CLEARANCE - lowest) / (eye - lowest), 0.9)
		middle = middle.lerp(camera.global_position, nearer)
	_halo.global_transform = Transform3D(facing.scaled(Vector3.ONE * (1.0 - nearer)), middle)


## The material that keeps glows off a sprite showing [param art]: drawn over it ([member GeometryInstance3D.material_overlay]).
static func shield_material(art: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHIELD_SHADER
	mat.render_priority = SHIELD_PRIORITY
	set_shield_art(mat, art)
	return mat


static func set_shield_art(mat: ShaderMaterial, art: Texture2D) -> void:
	# A sprite's mesh already points into the atlas.
	var atlas := art as AtlasTexture
	mat.set_shader_parameter(&"art", atlas.atlas if atlas != null else art)


## Draws a glow and a shield under [param holder] so their shaders are compiled ahead of play. Returns the materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var art: Texture2D = ImageTexture.create_from_image(image)
	var kept: Array[Material] = [_material(art, 1, 0.5, 0), shield_material(art)]
	for mat: Material in kept:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.2
		var mesh := MeshInstance3D.new()
		mesh.mesh = quad
		mesh.material_override = mat
		holder.add_child(mesh)
		mesh.global_transform = Transform3D(facing, at)
	return kept
