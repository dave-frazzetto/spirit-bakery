class_name ParasiteEyes
extends RefCounted
## Makes the eyes on infected drawings blink ([member SceneryArt.eyes], ADR
## `the-parasite-has-one-eye-in-three-sizes-that-blinks-from-the-sides`). The open eye is part of the drawing; this lays the
## halfway and closed one over it, a hair nearer to the camera. All eyes of one mesh of scenery are one mesh, a child of it,
## so they stand, fade and leave with it; the shader does the blinking, nothing runs per frame. Use: [method add] each
## drawing, then [method finish]; or [method for_drawing] for a drawing that is a node of its own.

const SHADER: Shader = preload("res://features/dungeon/world/parasite_eyes.gdshader")
## Width of one eye's square on the sheet, and the sheet's own size, in pixels.
const CELL := 17
const SHEET := 51.0
## Width of each size of eye, in pixels.
const SIZES: PackedInt32Array = [9, 13, 17]
## Metres an eye lies before its drawing: less than two neighbouring wall pieces are apart.
const BEFORE := 0.004
## Pulls every corner this many pixels inside its eye.
const UV_INSET := 0.02
const NODE_NAME := &"ParasiteEyes"
## Meta of the mesh: where on the ground each eye's drawing stands (PackedVector2Array), for [BossGloom].
const PLACES_META := &"stands_at"

## Shared by all eyes: [0] for upright drawings, [1] for those turned to the screen.
static var _materials: Array[ShaderMaterial] = []

var _points := PackedVector3Array()
var _uvs := PackedVector2Array()
var _more := PackedVector2Array()
var _colors := PackedColorArray()
var _places := PackedVector2Array()


## Adds the eyes of [param art] at [param infection]. [param corner] is where the upper left corner of [param shown] (the
## part of the drawing that is drawn, in its pixels) is, [param right] and [param down] how far one pixel reaches. An eye
## partly outside [param shown] is cut like its drawing. [param shade] and [param brightness] are the drawing's: the first a
## colour, the second as light. [param stands_at] is the drawing's place on the ground.
func add(art: SceneryArt, infection: int, corner: Vector3, right: Vector3, down: Vector3, shown: Rect2, shade: Color,
		brightness: float, stands_at: Vector2) -> void:
	for eye: Vector3i in art.eyes_at(infection):
		var size: int = SIZES[eye.z]
		var whole := Rect2(Vector2(eye.x, eye.y) - Vector2.ONE * (size / 2), Vector2.ONE * size)
		var part: Rect2 = whole.intersection(shown)
		if not part.has_area():
			continue
		var toward: Vector3 = right.cross(-down).normalized() * BEFORE
		var cell: Vector2 = Vector2(1, eye.z) * CELL + Vector2.ONE * ((CELL - size) / 2)
		var number: float = float(posmod(hash([corner.snappedf(0.01), eye]), 1000)) / 1000.0
		_places.append(stands_at)
		for share: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var at: Vector2 = part.position + part.size * share
			var out: Vector2 = at - shown.position
			_points.append(corner + right * out.x + down * out.y + toward)
			_uvs.append((cell + at - whole.position + (Vector2.ONE - share * 2.0) * UV_INSET) / SHEET)
			_more.append(Vector2(number, brightness))
			_colors.append(shade)


## The mesh of everything added, or null without any. [param turned]: the drawings turn to the screen about the node.
func finish(turned: bool = false) -> MeshInstance3D:
	if _points.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _more
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = NODE_NAME
	node.mesh = mesh
	node.material_override = materials()[1 if turned else 0]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(PLACES_META, _places)
	return node


## The eyes of one drawing standing on its node's place, or null without any.
static func for_drawing(art: SceneryArt, infection: int, brightness: float) -> MeshInstance3D:
	if art == null or art.eyes_at(infection).is_empty():
		return null
	var eyes := ParasiteEyes.new()
	var size: Vector2 = art.pixel_size()
	var pixel: float = 1.0 / SceneryArt.PIXELS_PER_METRE
	eyes.add(art, infection, Vector3(-size.x * 0.5, size.y, 0.0) * pixel, Vector3.RIGHT * pixel, Vector3.DOWN * pixel,
			Rect2(Vector2.ZERO, size), Color.WHITE, brightness, Vector2.ZERO)
	return eyes.finish()


## What a drawing's colours are multiplied by as light when its material or sprite carries [param value] as a colour.
static func as_light(value: float) -> float:
	return Color(value, value, value).srgb_to_linear().r


## The two shared materials: for upright drawings and for turned ones.
static func materials() -> Array[ShaderMaterial]:
	if _materials.is_empty():
		var settings := load(ParasiteEyeSettings.PATH) as ParasiteEyeSettings
		for turned: bool in [false, true]:
			var material := ShaderMaterial.new()
			material.shader = SHADER
			material.set_shader_parameter(&"sheet", settings.sheet)
			material.set_shader_parameter(&"blink_seconds", settings.blink_seconds)
			material.set_shader_parameter(&"closed_share", settings.closed_share)
			material.set_shader_parameter(&"every_seconds", settings.every_seconds)
			material.set_shader_parameter(&"turned", turned)
			_materials.append(material)
	return _materials


## Draws a shut eye under [param holder], so the shader is compiled ahead of play. Returns the material to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var material: ShaderMaterial = materials()[0].duplicate() as ShaderMaterial
	material.set_shader_parameter(&"blink_seconds", 1000.0)
	material.set_shader_parameter(&"every_seconds", Vector2.ONE * 1000.0)
	material.set_shader_parameter(&"closed_share", 1.0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = SceneryLook.quad(Vector2.ONE * 0.2)
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh)
	mesh.global_transform = Transform3D(facing, at)
	return [material]
