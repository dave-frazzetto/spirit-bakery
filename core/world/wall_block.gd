@tool
class_name WallBlock
extends StaticBody3D
## A low wall segment: a solid box the witch cannot cross. Kept low so the tilted
## camera sees over it. Rooms are outlined with these.

## Box size in metres (x, height, z). The box sits on the ground.
@export var size: Vector3 = Vector3(4, 0.7, 0.5):
	set(value):
		size = value
		_rebuild()
@export var color: Color = Color(0.36, 0.3, 0.38):
	set(value):
		color = value
		_rebuild()

## Off: the box is not drawn (the dungeon lays fog over its edge walls); it still stops the witch.
@export var drawn: bool = true:
	set(value):
		drawn = value
		if _mesh != null:
			_mesh.visible = value
## Wooden boards along the wall instead of a plain colour (the bakery, a witch's hut); [member color] tints them.
@export var planks: bool = false:
	set(value):
		planks = value
		_rebuild()
## Masonry instead of a plain colour, drawn by `stone_wall.gdshader` from world coordinates; [member color]
## colours the blocks.
@export var stone: bool = false:
	set(value):
		stone = value
		_rebuild()
## Metres covered by one repeat (four boards) of the wood.
@export_range(0.5, 10.0, 0.1) var plank_metres: float = 1.7:
	set(value):
		plank_metres = value
		_rebuild()

const STONE_SHADER: Shader = preload("res://core/world/stone_wall.gdshader")

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = WorldLayers.SOLID
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)
		_shape = CollisionShape3D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	_mesh.position = Vector3(0, size.y * 0.5, 0)
	_mesh.visible = drawn
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	if planks:
		# Mapped from three sides in world space, so the boards keep their size on every wall and run along it.
		mat.albedo_texture = GroundPatch.board_texture()
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(1.0 / GroundPatch.BOARD_STRETCH, 1.0, 1.0 / GroundPatch.BOARD_STRETCH) / plank_metres
	if stone and not planks:
		var stone_mat := ShaderMaterial.new()
		stone_mat.shader = STONE_SHADER
		stone_mat.set_shader_parameter(&"color", color)
		# The plain material in the wall's colour stands in while something fades the wall (a fight's FightFader can
		# only make a BaseMaterial3D translucent); the masonry comes back with the original material.
		stone_mat.set_meta(&"fade_stand_in", mat)
		_mesh.material_override = stone_mat
	else:
		_mesh.material_override = mat
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, maxf(size.y, 2.0), size.z)
	_shape.shape = shape
	_shape.position = Vector3(0, maxf(size.y, 2.0) * 0.5, 0)
