@tool
class_name GroundPatch
extends MeshInstance3D
## A flat piece of walkable ground: grass (SDD 14), floorboards or flagstones. Rooms are
## drawn with a few patches (rooms, corridors); the witch walks on the y = 0 plane,
## so the ground has no collision.

## Width (x) and depth (z) in metres.
@export var size: Vector2 = Vector2(10, 10):
	set(value):
		size = value
		_rebuild()
## Default: the dark abyss ground; rooms that set their own tint keep it.
@export var tint: Color = Color(0.22, 0.30, 0.18):
	set(value):
		tint = value
		_rebuild()
## Wooden floorboards instead of grass (indoor rooms: the bakery).
@export var planks: bool = false:
	set(value):
		planks = value
		_rebuild()
## Flagstones with creeping moss instead of grass (the abyss: [AbyssLook] turns its floors to stone), drawn by
## `stone_ground.gdshader` from world coordinates; [member tint] colours the slabs.
@export var stone: bool = false:
	set(value):
		stone = value
		_rebuild()
## Colour of the moss on the flagstones.
@export var moss_color: Color = Color(0.42, 0.08, 0.14):
	set(value):
		moss_color = value
		_rebuild()
## Share of the flagstones the moss patches cover (0 = none).
@export_range(0.0, 1.0, 0.01) var moss_amount: float = 0.3:
	set(value):
		moss_amount = value
		_rebuild()
## Size of one flagstone in metres.
@export_range(0.2, 4.0, 0.05) var slab_metres: float = 0.9:
	set(value):
		slab_metres = value
		_rebuild()
## Metres covered by one repeat of the grass (or floorboard) texture.
@export_range(0.5, 20.0, 0.5) var texture_metres: float = 4.0:
	set(value):
		texture_metres = value
		_rebuild()

## How many times longer than wide a repeat of boards is drawn: long boards, not bricks.
const BOARD_STRETCH := 4.0
const STONE_SHADER: Shader = preload("res://core/world/stone_ground.gdshader")

static var _grass: ImageTexture
static var _boards: ImageTexture


func _ready() -> void:
	_rebuild()


## Made anew from [member size] and the look every time: saved, they would put the whole texture into the room's scene.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"mesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _rebuild() -> void:
	if not is_node_ready():
		return
	var plane := PlaneMesh.new()
	plane.size = size
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stone:
		var stone_mat := ShaderMaterial.new()
		stone_mat.shader = STONE_SHADER
		stone_mat.set_shader_parameter(&"tint", tint)
		stone_mat.set_shader_parameter(&"moss_color", moss_color)
		stone_mat.set_shader_parameter(&"moss_amount", moss_amount)
		stone_mat.set_shader_parameter(&"slab_metres", slab_metres)
		material_override = stone_mat
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = board_texture() if planks else _grass_texture()
	mat.albedo_color = tint
	mat.uv1_scale = Vector3(size.x / (texture_metres * (BOARD_STRETCH if planks else 1.0)), size.y / texture_metres, 1)
	mat.texture_repeat = true
	mat.roughness = 1.0
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _grass_texture() -> ImageTexture:
	if _grass != null:
		return _grass
	var n: int = 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for y: int in n:
		for x: int in n:
			var v: float = 0.82 + rng.randf() * 0.12
			img.set_pixel(x, y, Color(v, v, v))
	# Blades: short darker and lighter strokes.
	for i: int in 260:
		var x: int = rng.randi_range(0, n - 1)
		var y: int = rng.randi_range(0, n - 1)
		var shade: float = 0.6 if rng.randf() < 0.6 else 1.0
		for k: int in 4:
			img.set_pixel((x + k / 3) % n, (y + k) % n, Color(shade, shade, shade))
	_grass = ImageTexture.create_from_image(img)
	return _grass


## Wooden boards (floors, and the walls of [WallBlock]): horizontal planks with their own shade, a dark seam between rows, staggered joints and a little grain.
static func board_texture() -> ImageTexture:
	if _boards != null:
		return _boards
	var n: int = 256
	var rows: int = 4
	var row_h: int = n / rows
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4321
	for row: int in rows:
		# Two boards per row, joined at a different place in every row.
		var joint: int = rng.randi_range(n / 5, n * 4 / 5)
		var shades: Array[float] = [0.84 + rng.randf() * 0.14, 0.84 + rng.randf() * 0.14]
		for y: int in row_h:
			var grain_y: float = 0.03 * sin(float(y) * 0.9 + row * 2.0)
			for x: int in n:
				var shade: float = shades[0] if x < joint else shades[1]
				var v: float = shade + grain_y + (rng.randf() - 0.5) * 0.05
				if y < 2:
					v *= 0.55
				if absi(x - joint) < 2:
					v *= 0.55
				img.set_pixel(x, row * row_h + y, Color(v, v, v))
	_boards = ImageTexture.create_from_image(img)
	return _boards
