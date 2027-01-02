class_name DungeonOverview
extends Control
## Read-only overview of the dungeon tree (Explorable Abyss SDD 3, 13): the node map, drawn top to bottom so the way
## leads down (ADR `the-dungeon-map-runs-top-to-bottom-and-scrolls`), showing where the witch is and where she has been.
## It never chooses a node; the witch travels by walking through doors. The host opens it with [method open] and closes
## it. Two to three levels fit on the screen: the mouse wheel or a trackpad scrolls it, on a touch screen a drag does.

## Touch: a tap (never a drag) or the close button asks the host to close the map.
signal close_requested

const MAP_NODE_VIEW: PackedScene = preload("res://features/dungeon/ui/map_node_view.tscn")

## The closing hint in touch mode (the desktop hint is the Hint label's text in the scene).
@export var touch_hint: String = "Walk through a door to go on. Drag to look deeper, tap to close"
## Width and height of a room's icon, in pixels.
@export_range(80.0, 280.0, 4.0) var node_side: float = 192.0
## Height at the top of the screen kept for the title, in pixels.
@export_range(0.0, 400.0, 1.0) var top_band: float = 140.0
## Height at the bottom of the screen kept for the hint, in pixels.
@export_range(0.0, 400.0, 1.0) var bottom_band: float = 90.0
## Height between the bands the rows are laid out for. On a taller screen the rows stand further apart, so it still shows
## two to three levels.
@export_range(200.0, 2000.0, 1.0) var layout_height: float = 850.0

var _map: DungeonMapData
var _views: Dictionary[StringName, MapNodeView] = {}
var _desktop_hint: String = ""
## How much further apart than laid out the rows stand (1 on a 16:9 screen).
var _stretch: float = 1.0
var _view_only: bool = false
var _gesture: TouchGesture
## The current or last finger scrolled the map (or stopped it while it coasted): its release closes nothing.
var _finger_scrolled: bool = false
var _last_scroll: int = 0
var _coasting: bool = false

@onready var _scroll: ScrollContainer = %Scroll
@onready var _content: Control = %Content
@onready var _map_root: Control = %Map
@onready var _lines: MapLines = %Lines
@onready var _nodes_root: Control = %NodesRoot
@onready var _hint: Label = %Hint
@onready var _hint_plate: Control = %HintPlate
@onready var _touch_only: TouchOnly = %TouchOnly
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	_desktop_hint = _hint.text
	_gesture = TouchGesture.from_settings(InputMode.settings)
	_scroll.scroll_deadzone = roundi(_gesture.tap_slop)
	_map_root.offset_left = -DungeonMapData.AREA_WIDTH * 0.5
	_map_root.offset_right = DungeonMapData.AREA_WIDTH * 0.5
	_close_button.pressed.connect(func() -> void:
		if not _finger_scrolled:
			close_requested.emit())
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	resized.connect(_on_resized)
	_refresh_hint()


func _refresh_hint() -> void:
	_hint.text = touch_hint if InputMode.is_touch() else _desktop_hint


## Shows [param run]'s map with the room the witch is in near the top, so what lies below it is seen. Call it once the
## map is visible. A later refresh is [method show_run], which leaves the player's scrolling alone.
func open(run: RunState) -> void:
	show_run(run)
	_gesture.cancel()
	_coasting = false
	if run != null and run.get_current_node() != null:
		look_at_point(run.get_current_node().map_position)


## Shows [param run]'s map and progress (builds the node icons the first time).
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
			segments.append({"from": place_of(node.map_position), "to": place_of(target.map_position), "style": style})
	_lines.set_segments(segments)


## Where the map point [param map_position] (a node's [member MapNodeData.map_position]) is drawn on the scrolling map.
func place_of(map_position: Vector2) -> Vector2:
	return Vector2(map_position.x, map_position.y * _stretch)


## Scrolls so that [param map_position] stands near the top, where the first level stands on an unscrolled map (as far as
## the map's end allows).
func look_at_point(map_position: Vector2) -> void:
	# The scroll bar learns the size of its content only at the next layout, and until then it would cut the value.
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.max_value = _content.custom_minimum_size.y
	bar.page = _scroll.size.y
	_scroll.scroll_vertical = roundi((map_position.y - DungeonMapData.MARGIN_TOP) * _stretch)
	_last_scroll = _scroll.scroll_vertical


## Only for looking at: no hint, no close button, and the player cannot scroll it (the map travel moves the view).
func set_view_only() -> void:
	_view_only = true
	_hint_plate.visible = false
	_touch_only.hidden_by_owner = true
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Takes [param token] onto the map, above the rooms: it scrolls with them. Its position is then in [method place_of] pixels.
func hold(token: Control) -> void:
	token.reparent(_map_root, false)


func get_node_view(id: StringName) -> MapNodeView:
	return _views.get(id)


## Pixels the map is scrolled down.
func get_scroll() -> int:
	return _scroll.scroll_vertical


func _build(map: DungeonMapData) -> void:
	_map = map
	for node: MapNodeData in map.nodes:
		var view: MapNodeView = MAP_NODE_VIEW.instantiate()
		_nodes_root.add_child(view)
		view.set_as_map_node(node_side)
		view.setup(node)
		_views[node.id] = view
	_lay_out()


## Places the rooms for the height of the screen.
func _lay_out() -> void:
	_stretch = maxf(1.0, (size.y - top_band - bottom_band) / layout_height)
	_map_root.offset_top = top_band
	_content.custom_minimum_size.y = top_band + _map.get_area().y * _stretch + bottom_band
	for node: MapNodeData in _map.nodes:
		_views[node.id].position = place_of(node.map_position) - Vector2(node_side, node_side) * 0.5


## The screen changed its shape: the rows move, the view stays on the same part of the map.
func _on_resized() -> void:
	if _map == null:
		return
	var old_stretch: float = _stretch
	var at := Vector2(0.0, DungeonMapData.MARGIN_TOP + float(_scroll.scroll_vertical) / old_stretch)
	_lay_out()
	_lines.scale_segments(_stretch / old_stretch)
	look_at_point(at)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	_coasting = _scroll.scroll_vertical != _last_scroll and not _gesture.is_down()
	_last_scroll = _scroll.scroll_vertical


## Touch: tells a tap from a drag over the whole screen. It only watches; the ScrollContainer does the scrolling.
func _input(event: InputEvent) -> void:
	if _view_only or not InputMode.is_touch() or not is_visible_in_tree():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	var drag := event as InputEventScreenDrag
	if drag != null:
		if drag.index == 0 and _gesture.move(drag.position, now) == TouchGesture.Kind.DRAG:
			_finger_scrolled = true
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.index != 0:
		_gesture.cancel() # a second finger: no tap
	elif touch.pressed:
		_finger_scrolled = _coasting
		var hit: Control = InputMode.control_at(touch.position)
		if hit == self or (hit != null and is_ancestor_of(hit)):
			_gesture.press(touch.position, now)
	else:
		var kind: TouchGesture.Kind = _gesture.release(touch.position, now)
		if (kind == TouchGesture.Kind.TAP or kind == TouchGesture.Kind.DOUBLE_TAP) and not _finger_scrolled:
			close_requested.emit()
			get_viewport().set_input_as_handled()
