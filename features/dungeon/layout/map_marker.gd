@tool
class_name MapMarker
extends Control
## One stop of a hand-authored dungeon map (child of a [DungeonLayout]).
## Drag it in the 2D editor to place it; the node NAME is its id. Pick the stops
## reachable from here in [member next]. The run reads only the [MapNodeData]
## built from this, so procedurally generated maps can skip markers entirely.

const SIZE := Vector2(130, 130)
const KIND_COLORS: Array[Color] = [Color(0.75, 0.25, 0.25), Color(0.35, 0.55, 0.30), Color(0.90, 0.55, 0.20), Color(0.45, 0.25, 0.50), Color(0.72, 0.64, 0.48)]

@export var kind: MapNodeData.Kind = MapNodeData.Kind.COMBAT:
	set(value):
		kind = value
		_changed()
## The last combat: winning it ends the run.
@export var is_final: bool = false:
	set(value):
		is_final = value
		_changed()
## Stops reachable from here (forward only): pick other MapMarkers of the layout.
## (Typed as Control: a script referencing its own class in an exported array
## leaks at exit in Godot 4.7.)
@export var next: Array[Control] = []:
	set(value):
		next = value
		_changed()
## Combat stops: guard encounter per exit door slot (final stop: index 0 is the boss).
## Empty entries use the room layout's default.
@export var guard_encounters: Array[EncounterData] = []
## Combat stops: encounter per optional enemy slot. Empty entries use the room layout's default.
@export var optional_encounters: Array[EncounterData] = []
## Room layout played here instead of the catalog's room for the kind (a one-off room).
## Empty = the room catalog picks.
@export var room: PackedScene
## Combat stops: path (inside the room layout) of the gathering spot a sacrificial well replaces, e.g.
## WestSection/SpookyBarrel. Empty = no well.
@export var well_spot: NodePath
## How the room is stitched at run time; empty = the unique hand-made `room` above is played (no hand-made fallback).
@export var recipe: RoomRecipe


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Engine.is_editor_hint():
		item_rect_changed.connect(_changed)


## Centre of the marker in layout coordinates (what the map draws at).
func get_center() -> Vector2:
	return position + SIZE * 0.5


func to_node_data() -> MapNodeData:
	var data := MapNodeData.new()
	data.id = StringName(name)
	data.kind = kind
	data.is_final = is_final
	data.map_position = get_center()
	data.guard_encounters = guard_encounters.duplicate()
	data.optional_encounters = optional_encounters.duplicate()
	data.room = room
	data.well_spot = well_spot
	data.recipe = recipe
	for target: Control in next:
		if target is MapMarker:
			data.next.append(StringName(target.name))
	return data


func _draw() -> void:
	# Editor-only preview; at runtime the layout is never shown.
	var layout: DungeonLayout = get_parent() as DungeonLayout
	if not (Engine.is_editor_hint() or (layout != null and layout.preview)):
		return
	var rect := Rect2(Vector2.ZERO, SIZE)
	draw_rect(rect, KIND_COLORS[kind], true)
	draw_rect(rect, Color.WHITE if is_final else Color(0, 0, 0, 0.6), false, 6.0 if is_final else 3.0)
	var label: String = "FINAL" if is_final else ["COMBAT", "CAULDRON", "CAMPFIRE", "ALTAR", "SHOP"][kind]
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(0, 58), label, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 18, Color.WHITE)
	draw_string(font, Vector2(0, 84), String(name), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 13, Color(1, 1, 1, 0.8))


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not get_parent() is DungeonLayout:
		warnings.append("A MapMarker must be a direct child of a DungeonLayout.")
	if is_final and kind != MapNodeData.Kind.COMBAT and kind != MapNodeData.Kind.SHOP:
		warnings.append("The final stop must be a combat or a shop (a last shop before the boss).")
	if not is_final and next.is_empty():
		warnings.append("Dead end: pick at least one stop in 'next' or mark this as final.")
	for target: Control in next:
		if not target is MapMarker:
			warnings.append("Every entry of 'next' must be another MapMarker.")
			break
	return warnings


func _changed() -> void:
	queue_redraw()
	if Engine.is_editor_hint() and is_inside_tree():
		update_configuration_warnings()
		var layout: Node = get_parent()
		if layout is CanvasItem:
			(layout as CanvasItem).queue_redraw()
			layout.update_configuration_warnings()
