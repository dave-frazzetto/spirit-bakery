extends Node
## Screenshot probe for the overview map (tools/web_shots, runs invisibly in a web build): the map opened on the first, a
## middle and the last level, scrolled by the wheel or (with ?touch=1) by a finger, and the last trip of the run. Prints
## what a drag and a tap did.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/map_overview_probe.gd <png prefix> 1920x1080 [?touch=1]

## Seconds after the start of the trip of each shot, and its name.
const TRIP_SHOTS: Array = [[0.5, "trip_a"], [1.0, "trip_b"], [1.5, "trip_c"]]

var host: Node
var _dungeon: DungeonRun


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	for i: int in 400:
		await get_tree().process_frame
		_dungeon = SceneRouter.current_scene_node as DungeonRun
		if _dungeon != null and _dungeon.get_world() != null and _dungeon.get_state() == DungeonRun.State.EXPLORING:
			break
	await get_tree().create_timer(2.0).timeout # the loading notice fades
	var state: RunState = _dungeon.get_run()
	var first: MapNodeData = state.map.get_start_nodes()[0]
	var here: StringName = state.current_node_id
	state.current_node_id = first.id
	await _open_and_shoot("level_1")
	await _scroll_it()
	state.current_node_id = here
	await get_tree().create_timer(1.0).timeout
	while state.get_current_node().level < 4:
		state.enter_node(state.get_available_nodes()[0].id)
	await _open_and_shoot("level_4")
	await _trip("mid")
	while state.get_current_node().level < state.map.nodes.back().level - 1:
		state.enter_node(state.get_available_nodes()[0].id)
	await _trip("last")
	await _open_and_shoot("level_last")


func _open_and_shoot(shot_name: String) -> void:
	if not _dungeon.is_overview_open():
		_dungeon.toggle_overview()
	# The very first drawn frame must already stand at the right place.
	print("map probe: ", shot_name, " scroll at once ", _dungeon.get_overview().get_scroll())
	await host.shot(shot_name)
	await get_tree().create_timer(0.3).timeout
	print("map probe: ", shot_name, " scroll later ", _dungeon.get_overview().get_scroll())
	if shot_name != "level_1":
		_dungeon.toggle_overview()


func _scroll_it() -> void:
	var view: DungeonOverview = _dungeon.get_overview()
	if not InputMode.is_touch():
		for i: int in 3:
			_mouse(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(500, 500))
			await get_tree().create_timer(0.1).timeout
		print("map probe: wheel scrolled to ", view.get_scroll(), ", open ", _dungeon.is_overview_open())
	else:
		var at := Vector2(500, 700)
		_mouse(MOUSE_BUTTON_LEFT, true, at)
		for i: int in 12:
			await get_tree().process_frame
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(0, -25)
			at += motion.relative
			motion.position = _to_window(at)
			motion.global_position = motion.position
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(motion)
		await get_tree().process_frame
		_mouse(MOUSE_BUTTON_LEFT, false, at)
		await get_tree().create_timer(0.1).timeout
		print("map probe: drag scrolled to ", view.get_scroll(), ", open ", _dungeon.is_overview_open())
		await get_tree().create_timer(2.0).timeout
		print("map probe: after coasting ", view.get_scroll(), ", open ", _dungeon.is_overview_open())
	await host.shot("scrolled")
	if InputMode.is_touch():
		_mouse(MOUSE_BUTTON_LEFT, true, Vector2(500, 500))
		await get_tree().create_timer(0.1).timeout
		_mouse(MOUSE_BUTTON_LEFT, false, Vector2(500, 500))
		await get_tree().create_timer(0.1).timeout
		print("map probe: after a tap, open ", _dungeon.is_overview_open())
		_dungeon.toggle_overview()
		await get_tree().create_timer(0.2).timeout
		var button: Control = view.get_node(^"%CloseButton") as Control
		_mouse(MOUSE_BUTTON_LEFT, true, button.get_global_rect().get_center())
		await get_tree().create_timer(0.1).timeout
		_mouse(MOUSE_BUTTON_LEFT, false, button.get_global_rect().get_center())
		await get_tree().create_timer(0.1).timeout
		print("map probe: after the close button, open ", _dungeon.is_overview_open())
	if _dungeon.is_overview_open():
		_dungeon.toggle_overview()


## The trip to the first room below, with the map travel scene alone (no room loads behind it).
func _trip(shot_name: String) -> void:
	var travel: MapTravel = _dungeon.get_node(^"%MapTravel") as MapTravel
	var state: RunState = _dungeon.get_run()
	await travel.cover(state)
	state.enter_node(state.get_available_nodes()[0].id)
	travel.travel(state)
	var elapsed: float = 0.0
	for shot: Array in TRIP_SHOTS:
		await get_tree().create_timer(shot[0] - elapsed).timeout
		elapsed = shot[0]
		await host.shot("%s_%s" % [shot_name, shot[1]])
	await get_tree().create_timer(1.5).timeout
	travel.stop()


func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.factor = 1.0
	event.position = _to_window(at)
	event.global_position = event.position
	Input.parse_input_event(event)


## Input events come in window pixels, the map is laid out in game pixels.
func _to_window(at: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * at
