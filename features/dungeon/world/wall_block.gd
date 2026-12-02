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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	_mesh.material_override = mat
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, maxf(size.y, 2.0), size.z)
	_shape.shape = shape
	_shape.position = Vector3(0, maxf(size.y, 2.0) * 0.5, 0)
