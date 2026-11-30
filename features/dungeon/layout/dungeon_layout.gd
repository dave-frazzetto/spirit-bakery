@tool
class_name DungeonLayout
extends Control
## A hand-authored dungeon map: a scene whose [MapMarker] children are the stops
## (drag them in the 2D editor, link them through each marker's `next`). The editor
## draws the links and shows map problems as configuration warnings.
## [method to_map_data] turns it into the [DungeonMapData] the run uses; a future
## procedural generator can produce that data directly instead.

## Size of the map area on the dungeon screen (markers are placed inside it).
const AREA := Vector2(1720, 700)

@export var display_name: String = "The Abyss"
## Cards offered after each won combat.
@export var reward_pool: RewardPool

## Draw the editor preview (links, markers) outside the editor too: screenshots and docs.
var preview: bool = false


## Instantiates [param scene] (a DungeonLayout scene) and returns its map data.
static func build(scene: PackedScene) -> DungeonMapData:
	if scene == null:
		return null
	var layout: DungeonLayout = scene.instantiate() as DungeonLayout
	if layout == null:
		push_error("DungeonLayout.build: scene root is not a DungeonLayout")
		return null
	var data: DungeonMapData = layout.to_map_data()
	layout.free()
	return data


func get_markers() -> Array[MapMarker]:
	var markers: Array[MapMarker] = []
	for child: Node in get_children():
		if child is MapMarker:
			markers.append(child as MapMarker)
	return markers


func to_map_data() -> DungeonMapData:
	var data := DungeonMapData.new()
	data.display_name = display_name
	data.reward_pool = reward_pool
	for marker: MapMarker in get_markers():
		data.nodes.append(marker.to_node_data())
	data.compute_levels()
	return data


func _ready() -> void:
	size = AREA
	if Engine.is_editor_hint():
		child_order_changed.connect(_refresh_editor)


func _process(_delta: float) -> void:
	# Keep the link preview in sync while markers are dragged in the editor.
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	if not (Engine.is_editor_hint() or preview):
		return
	draw_rect(Rect2(Vector2.ZERO, AREA), Color(0.08, 0.06, 0.12), true)
	for marker: MapMarker in get_markers():
		for target: Control in marker.next:
			if not target is MapMarker:
				continue
			var from: Vector2 = marker.get_center()
			var to: Vector2 = (target as MapMarker).get_center()
			draw_line(from, to, Color(0.8, 0.8, 1.0, 0.8), 4.0)
			# Arrow head near the target shows the direction of travel.
			var dir: Vector2 = (to - from).normalized()
			var tip: Vector2 = to - dir * 72.0
			draw_line(tip, tip - dir.rotated(0.5) * 22.0, Color(0.8, 0.8, 1.0, 0.8), 4.0)
			draw_line(tip, tip - dir.rotated(-0.5) * 22.0, Color(0.8, 0.8, 1.0, 0.8), 4.0)


func _get_configuration_warnings() -> PackedStringArray:
	if get_markers().is_empty():
		return PackedStringArray(["Add MapMarker children: each one is a stop on the map."])
	return to_map_data().validate()


func _refresh_editor() -> void:
	update_configuration_warnings()
	queue_redraw()
