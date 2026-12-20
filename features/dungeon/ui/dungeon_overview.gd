class_name DungeonOverview
extends Control
## Read-only overview of the dungeon tree (Explorable Abyss SDD 3, 13): the old 2D
## node map, showing where the witch is and where she has been. It never chooses a
## node; the witch travels by walking through doors. The host opens and closes it.

const MAP_NODE_VIEW: PackedScene = preload("res://features/dungeon/ui/map_node_view.tscn")

## The closing hint in touch mode (the desktop hint is the Hint label's text in the scene).
@export var touch_hint: String = "Walk through a door to go on. Tap the map to close it"

@onready var _lines: MapLines = %Lines
@onready var _nodes_root: Control = %NodesRoot

var _views: Dictionary[StringName, MapNodeView] = {}
var _desktop_hint: String = ""

@onready var _hint: Label = %Hint


func _ready() -> void:
	_desktop_hint = _hint.text
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


func _refresh_hint() -> void:
	_hint.text = touch_hint if InputMode.is_touch() else _desktop_hint


## Shows [param run]'s map and progress (rebuilds the node icons when the map changed).
func show_run(run: RunState) -> void:
	if run == null or run.map == null:
		return
	if _views.is_empty():
		_build(run.map)
	var next_ids: Array[StringName] = []
	for node: MapNodeData in run.get_available_nodes():
		next_ids.append(node.id)
	for id: StringName in _views:
		var state: MapNodeView.State = MapNodeView.State.LOCKED
		if id == run.current_node_id:
			state = MapNodeView.State.CURRENT
		elif run.has_visited(id):
			state = MapNodeView.State.VISITED
		_views[id].set_state(state)
		# Never clickable: set_state enables only AVAILABLE, which the overview never uses.
		_views[id].mouse_filter = Control.MOUSE_FILTER_IGNORE
	var segments: Array[Dictionary] = []
	for node: MapNodeData in run.map.nodes:
		for target: MapNodeData in run.map.get_next_nodes(node.id):
			var style: MapLines.Style = MapLines.Style.IDLE
			if run.has_visited(node.id) and run.has_visited(target.id):
				style = MapLines.Style.TRAVELLED
			elif node.id == run.current_node_id and next_ids.has(target.id):
				style = MapLines.Style.REACHABLE
			segments.append({"from": node.map_position, "to": target.map_position, "style": style})
	_lines.set_segments(segments)


## The global position of the map point [param map_position] (a node's [member MapNodeData.map_position]).
func map_point_to_global(map_position: Vector2) -> Vector2:
	return _nodes_root.get_global_transform() * map_position


## Shows or hides the closing hint (the map travel has nothing to close).
func set_hint_visible(on: bool) -> void:
	_hint.visible = on


func get_node_view(id: StringName) -> MapNodeView:
	return _views.get(id)


func _build(map: DungeonMapData) -> void:
	for node: MapNodeData in map.nodes:
		var view: MapNodeView = MAP_NODE_VIEW.instantiate()
		_nodes_root.add_child(view)
		view.setup(node)
		_views[node.id] = view
