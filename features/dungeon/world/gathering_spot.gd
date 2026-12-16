@tool
class_name GatheringSpot
extends Node3D
## A prop the witch harvests with the interact button (SDD 9): every press gives
## [member yields] until [member presses] run out, then it shows as depleted.
## Rules live in [GatherSpotState]; this node only shows them.

## Name written on the prop ("bush", "tree", "barrel").
@export var label_text: String = "bush":
	set(value):
		label_text = value
		_refresh()
## Ingredients given by one press.
@export var yields: Array[IngredientAmount] = []
## Presses before the spot is depleted.
@export_range(1, 20) var presses: int = 3
@export var color: Color = Color(0.25, 0.55, 0.25):
	set(value):
		color = value
		_refresh()
@export var decoration: PlaceholderPainter.Decoration = PlaceholderPainter.Decoration.BERRIES:
	set(value):
		decoration = value
		_refresh()
@export var block_size: Vector2 = Vector2(1.0, 0.9):
	set(value):
		block_size = value
		_refresh()
## How close the witch must stand to harvest, in metres.
@export_range(0.5, 5.0, 0.1) var interact_radius: float = 1.6

var _state: GatherSpotState
var _visual: PlaceholderBillboard
var _area: Area3D


func _ready() -> void:
	_state = GatherSpotState.new(yields, presses)
	_visual = PlaceholderBillboard.new()
	_visual.eyes = false
	_visual.label_font_size = 56
	add_child(_visual, false, Node.INTERNAL_MODE_FRONT)
	var body := StaticBody3D.new()
	body.collision_layer = WorldLayers.SOLID
	body.collision_mask = 0
	var body_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(block_size.x * 0.8, 1.5, 0.6)
	body_col.shape = box
	body_col.position = Vector3(0, 0.75, 0)
	body.add_child(body_col)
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
	_refresh()


## One press: the bundle (ingredient id -> count), empty once depleted.
func harvest() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = _state.harvest()
	_refresh()
	return bundle


## Sets the presses left (a resumed room), clamped to 0..[member presses].
func set_presses_left(count: int) -> void:
	if _state != null:
		_state.presses_left = clampi(count, 0, presses)
		_refresh()


func is_depleted() -> bool:
	return _state == null or _state.is_depleted()


func get_presses_left() -> int:
	return 0 if _state == null else _state.presses_left


func get_state() -> GatherSpotState:
	return _state


func is_in_reach(body: Node3D) -> bool:
	return _area != null and _area.overlaps_body(body)


func _refresh() -> void:
	if _visual == null:
		return
	_visual.block_size = block_size
	_visual.color = color
	_visual.decoration = decoration
	if _state == null or Engine.is_editor_hint():
		_visual.label_text = label_text
		return
	# No name on the prop: the icons show in the interact prompt when the witch is close.
	_visual.label_text = "" if _state.is_depleted() else "x%d" % _state.presses_left
	_visual.set_dimmed(_state.is_depleted())
