class_name SolidFoot
extends StaticBody3D
## The small box at the foot of a decoration that stops the witch and the enemies. Put it under the decoration's
## billboard: [RoomAssembler] does so for a solid [CosmeticProp]; a hand-placed one is added by hand and names its
## [member prop], or its own [member foot] when it has none (a rock, a dead tree).
## Fights pay it no heed (the decoration is gone then); [RoomWorld] moves the witch out of one afterwards ([FootPush]).

## Heights in metres, below and above the line enemies look along ([constant WorldEnemy.EYE_HEIGHT]).
const LOW := 0.4
const TALL := 1.5

## The prop whose foot this is; its numbers are used instead of the ones below.
@export var prop: CosmeticProp
## Width and depth of the box in metres.
@export var foot: Vector2 = Vector2(0.4, 0.25)
## True: it also hides the witch from enemies.
@export var blocks_sight: bool = false


func _init() -> void:
	collision_layer = WorldLayers.SOLID
	collision_mask = 0


func _ready() -> void:
	var box: Rect2 = local_box()
	if not box.has_area():
		return
	var height: float = TALL if (prop.blocks_sight if prop != null else blocks_sight) else LOW
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x, height, box.size.y)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(box.get_center().x, height * 0.5, box.get_center().y)
	add_child(col, false, Node.INTERNAL_MODE_FRONT)


## The box (x, z), relative to this node.
func local_box() -> Rect2:
	return prop.foot_box(Vector2.ZERO) if prop != null else Rect2(-foot * 0.5, foot)


## The box on the ground of the room (x, z); only in the tree.
func world_box() -> Rect2:
	var box: Rect2 = local_box()
	box.position += Vector2(global_position.x, global_position.z)
	return box
