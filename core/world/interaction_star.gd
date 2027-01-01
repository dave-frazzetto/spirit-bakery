@tool
class_name InteractionStar
extends Node3D
## The small white star that says "you can use this" (ADR usable-things-carry-one-white-star-that-flashes-now-and-then).
## A small star always shows; now and then, each star at its own moment, it flashes to its full size with a pale purple
## glow. Look and timing are the one [InteractionStarSettings] of the game.
##
## Under a [PlaceholderBillboard] it finds the upper right of the drawing by itself ([member InteractionStarSettings.offset])
## and moves with it; anywhere else it shows where it stands. Whoever owns the thing sets [member usable].

## The glow lies this far behind the star, which cuts it out.
const GLOW_BEHIND := 0.02

## Off = no star: the thing is used up, or cannot be used now.
@export var usable: bool = true:
	set(value):
		if value != usable:
			usable = value
			_refresh()
## Moves the star from its place, in its own pixels (right, up).
@export var nudge_px: Vector2 = Vector2.ZERO
## Null = the shared `data/world/interaction_star.tres`.
@export var settings: InteractionStarSettings

var _rest: MeshInstance3D
var _full: MeshInstance3D
var _glow: MeshInstance3D
var _flashing: bool = false
## Seconds left of the rest or the flash.
var _left: float = 0.0
## What it was last placed for ([method _place]): the camera, the point on its thing (INF: place it again) and [member nudge_px].
var _seen_camera: Transform3D
var _seen_point: Vector3 = Vector3.INF
var _seen_nudge: Vector2
## Its own generator: the game's seeded randomness is untouched.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if settings == null:
		settings = InteractionStarSettings.load_default()
	_rng.randomize()
	_rest = _add_sheet(settings.rest, star_material(settings.rest))
	_full = _add_sheet(settings.full, star_material(settings.full))
	_glow = _add_sheet(settings.glow, glow_material(settings.glow, settings.glow_strength))
	_refresh()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_set_flashing(not _flashing)
	_place()


func is_flashing() -> bool:
	return _flashing


## Flashes now, for the usual time (the warm-up draws the whole star; screenshots).
func flash() -> void:
	_set_flashing(true)


func _refresh() -> void:
	if _rest == null:
		return
	visible = usable
	set_process(usable)
	_set_flashing(false)
	# The first flash comes at any moment, so the stars of a room never start in step.
	_left = _rng.randf() * settings.pause_max
	if usable and is_inside_tree():
		_place()


func _set_flashing(on: bool) -> void:
	_flashing = on
	_left = settings.flash_seconds if on else settings.pause(_rng.randf())
	_rest.visible = not on
	_full.visible = on
	_glow.visible = on


## Does nothing while neither its point on the thing nor the camera has moved since the last time.
func _place() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var thing := get_parent() as PlaceholderBillboard
	# The point, not the thing's transform: the drawing hops and sways by itself.
	var at: Vector3 = thing.get_point_global(settings.offset) if thing != null else global_position
	if camera != null and at == _seen_point and camera.global_transform == _seen_camera and nudge_px == _seen_nudge:
		return
	_seen_point = at if camera != null else Vector3.INF
	_seen_camera = camera.global_transform if camera != null else Transform3D.IDENTITY
	_seen_nudge = nudge_px
	var facing: Basis = camera.global_basis.orthonormalized() if camera != null \
			else Basis.from_euler(CameraSettings.load_default().view_rotation())
	at += (facing.x * nudge_px.x + facing.y * nudge_px.y) * settings.size / InteractionStarSettings.PIXELS_PER_METRE
	var nearer: Vector3 = at.direction_to(camera.global_position) if camera != null else facing.z
	at += nearer * settings.towards_camera
	_rest.global_transform = Transform3D(facing, at)
	_full.global_transform = Transform3D(facing, at)
	_glow.global_transform = Transform3D(facing, at - nearer * GLOW_BEHIND)


func _add_sheet(drawing: Texture2D, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	if drawing != null:
		var quad := QuadMesh.new()
		quad.size = settings.size_metres(drawing)
		mesh.mesh = quad
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its size and lean are its own, whatever the thing does (a gathering spot shrinks away).
	mesh.top_level = true
	add_child(mesh, false, Node.INTERNAL_MODE_FRONT)
	return mesh


## Plain materials, not shaders, so a fight can fade a star with its thing.
static func star_material(drawing: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.disable_fog = true
	mat.albedo_texture = drawing
	return mat


## Added to what is behind it. Unlike a [GlowSprite] it ignores the glow shield: it is a glint on the thing itself.
static func glow_material(drawing: Texture2D, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.disable_fog = true
	mat.render_priority = 1
	mat.albedo_texture = drawing
	mat.albedo_color = Color(1.0, 1.0, 1.0, strength)
	return mat


## Draws a star and its glow under [param holder] so their shaders are compiled ahead of play. Returns the materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var look: InteractionStarSettings = InteractionStarSettings.load_default()
	var kept: Array[Material] = [star_material(look.full), glow_material(look.glow, look.glow_strength)]
	for mat: Material in kept:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.2
		var mesh := MeshInstance3D.new()
		mesh.mesh = quad
		mesh.material_override = mat
		holder.add_child(mesh)
		mesh.global_transform = Transform3D(facing, at)
	return kept
