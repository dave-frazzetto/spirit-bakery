@tool
class_name SacrificialWell
extends Node3D
## A sacrificial well (PRD obi-level-and-sacrificial-well): a dark stone well with blood at its lip that asks for
## bones. The witch walks up and presses interact ("Approach"); the room world reports it and the host runs the
## talk and the feeding ([WellRules]). Once fed it goes dark for good, like a used perk centrepiece. Placed by
## [RoomWorld] where [member RoomLayout.well_spot] names a gathering spot; [member well_id] is the map node id.

const STAR_SCENE: PackedScene = preload("res://core/world/interaction_star.tscn")

## How close the witch must stand to approach it, in metres.
@export_range(0.5, 5.0, 0.1) var interact_radius: float = 2.0
## The drawing, at its own size; [member block_size] stays what the witch bumps into.
@export var art: SceneryArt = preload("res://data/dungeon/scenery/shared/sacrificial_well.tres")
## Height of the drawing's bloody lip over its foot, in metres: where the blood drops start.
@export_range(0.0, 2.0, 0.01) var lip_height: float = 0.45
## Placeholder look.
@export var stone_color: Color = Color(0.3, 0.26, 0.3)
@export var block_size: Vector2 = Vector2(1.5, 1.2)

## The well's id in the run (its map node id).
var well_id: StringName = &""
var _spent: bool = false
var _visual: PlaceholderBillboard
var _area: Area3D
var _star: InteractionStar


func _ready() -> void:
	add_to_group(FightFader.DECOR_GROUP)
	_visual = PlaceholderBillboard.new()
	_visual.eyes = false
	_visual.label_text = "well"
	_visual.label_font_size = 56
	_visual.block_size = block_size
	_visual.color = stone_color
	_visual.decoration = PlaceholderPainter.Decoration.BLOOD
	SceneryLook.show_on(_visual, art)
	add_child(_visual, false, Node.INTERNAL_MODE_FRONT)
	_star = STAR_SCENE.instantiate() as InteractionStar
	_visual.add_child(_star)
	var body := StaticBody3D.new()
	body.collision_layer = WorldLayers.SOLID
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(block_size.x * 0.8, 1.5, 0.7)
	col.shape = box
	col.position = Vector3(0, 0.75, 0)
	body.add_child(col)
	add_child(body, false, Node.INTERNAL_MODE_FRONT)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = WorldLayers.WITCH
	_area.monitorable = false
	var area_col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interact_radius
	area_col.shape = sphere
	_area.add_child(area_col)
	add_child(_area, false, Node.INTERNAL_MODE_FRONT)
	set_spent(_spent)


func is_in_reach(body: Node3D) -> bool:
	return _area != null and _area.overlaps_body(body)


## Dark for good and without its star once fed (it still answers with its "spent" line).
func set_spent(spent: bool) -> void:
	_spent = spent
	if _visual != null:
		_visual.set_dimmed(spent)
		_star.usable = not spent


func is_spent() -> bool:
	return _spent


## Where the blood drops start, in world space (the well's lip).
func get_lip_global() -> Vector3:
	return _visual.get_top_global(lip_height - _visual.get_block_height()) if _visual != null else global_position


## Width of the shadow under it, in metres.
func get_shadow_width() -> float:
	return _visual.block_size.x if _visual != null else block_size.x


## How far behind its foot the middle of that shadow lies, in metres.
func get_shadow_back() -> float:
	return art.shadow_back_metres() if art != null else 0.0
