class_name AbyssBackdrop
extends Node3D
## Dark mist walls round a room's floor that the low fight camera sees instead of the hard edge of the ground
## patches and an empty void past them (SDD 9, Staging: Backdrop). Built in code, up to four unshaded vertical
## quads (one per side, [AbyssBackdropSettings]) with a gradient that is opaque at the bottom and clear at the top,
## in the colour of the room's background. Shown only during a depth fight, so exploring and the shop front keep
## their look. No fog, no depth of field: it works on the compatibility renderer and on the web.

var _settings: AbyssBackdropSettings
var _walls: Array[MeshInstance3D] = []
var _alpha: float = 0.0
var _tween: Tween
var _bounds: Rect2 = Rect2()
var _has_bounds: bool = false
var _shown: bool = false
## The mist's colour when set ([method set_color]: the room's void), else the settings' colour.
var _color_override: Color = Color(0, 0, 0, 0)
var _has_color_override: bool = false


func _init() -> void:
	name = "AbyssBackdrop"
	visible = false


func configure(settings: AbyssBackdropSettings) -> void:
	_settings = settings
	_rebuild()


## Places the walls round [param floor_bounds] (x, z of the united ground patches). An empty rect: no backdrop.
func fit_to(floor_bounds: Rect2) -> void:
	_has_bounds = floor_bounds.size.x > 0.0 and floor_bounds.size.y > 0.0
	_bounds = floor_bounds
	_rebuild()


## Paints the mist [param color] (the void of the room's look) instead of the settings' colour.
func set_color(color: Color) -> void:
	_color_override = color
	_has_color_override = true
	_set_alpha(_alpha)


func is_shown() -> bool:
	return _shown


## True when the backdrop has walls to show (enabled, has floor bounds).
func is_usable() -> bool:
	return _settings != null and _settings.enabled and _has_bounds and not _walls.is_empty()


## Fades the walls in over [param seconds] (<= 0: at once). Idempotent.
func show_for_fight(seconds: float) -> void:
	if not is_usable():
		return
	_shown = true
	_fade(1.0, seconds)


## Fades the walls out; they are hidden when done. Idempotent.
func hide_after_fight(seconds: float) -> void:
	_shown = false
	_fade(0.0, seconds)


func _fade(target: float, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if target > 0.0:
		visible = true
	if seconds <= 0.0 or not is_inside_tree():
		_set_alpha(target)
		return
	_tween = create_tween()
	_tween.tween_method(_set_alpha, _alpha, target, seconds)


func _set_alpha(a: float) -> void:
	_alpha = a
	visible = a > 0.001
	for wall: MeshInstance3D in _walls:
		var mat := wall.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(_color_override if _has_color_override else _settings.color, a)


func _rebuild() -> void:
	for wall: MeshInstance3D in _walls:
		if is_instance_valid(wall):
			wall.queue_free()
	_walls.clear()
	if _settings == null or not _settings.enabled or not _has_bounds:
		return
	var margin: float = _settings.mist_margin
	var height: float = _settings.mist_height
	var b: Rect2 = _bounds
	var wide_x: float = b.size.x + margin * 2.0
	var wide_z: float = b.size.y + margin * 2.0
	var centre := Vector2(b.position.x + b.size.x * 0.5, b.position.y + b.size.y * 0.5)
	if _settings.sides_north:
		_add_wall(Vector3(centre.x, 0.0, b.position.y - margin), 0.0, wide_x, height)
	if _settings.sides_south:
		_add_wall(Vector3(centre.x, 0.0, b.end.y + margin), PI, wide_x, height)
	if _settings.sides_west:
		_add_wall(Vector3(b.position.x - margin, 0.0, centre.y), PI * 0.5, wide_z, height)
	if _settings.sides_east:
		_add_wall(Vector3(b.end.x + margin, 0.0, centre.y), -PI * 0.5, wide_z, height)
	_set_alpha(_alpha)


func _add_wall(at: Vector3, yaw: float, width: float, height: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var wall := MeshInstance3D.new()
	wall.mesh = quad
	wall.position = at + Vector3(0, height * 0.5 - 0.5, 0)
	wall.rotation.y = yaw
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.material_override = mist_material(_settings.mist_alpha, Color(_settings.color, _alpha))
	add_child(wall)
	_walls.append(wall)


static func mist_material(bottom_alpha: float, color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _gradient_texture(bottom_alpha)
	# The clear top must not take from the solid bottom.
	mat.texture_repeat = false
	mat.albedo_color = color
	mat.render_priority = -128
	mat.no_depth_test = false
	return mat


## A 1 x 64 white strip whose alpha is [param bottom_alpha] at the bottom of the quad and 0 at the top.
static func _gradient_texture(bottom_alpha: float) -> ImageTexture:
	var rows: int = 64
	var img := Image.create_empty(1, rows, false, Image.FORMAT_RGBA8)
	for y: int in rows:
		var t: float = float(y) / float(rows - 1)
		img.set_pixel(0, y, Color(1, 1, 1, bottom_alpha * t))
	return ImageTexture.create_from_image(img)
