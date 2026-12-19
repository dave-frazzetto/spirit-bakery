extends Node
## Exploration benchmark (windowed): runs a real dungeon run, loads each room in turn, walks the witch in a fixed
## pattern for a fixed time and prints frame-time stats, Performance monitors, the room-load hitch and a camera
## smoothness figure (frame-to-frame change of the witch's on-screen speed, in pixels).
## Run: $GODOT --always-on-top --path . [--rendering-driver opengl3|opengl3_angle] res://tools/perf/explore_bench.tscn --
##      [seconds_per_room] [room ...] [--novsync] [--shot=<dir>] [--hide=<Node3D class>]
## Rooms are names in data/dungeon/unique_rooms/ (default: abyss_edge_room prologue_room). Frames over 50 ms are
## logged as spikes; hidden_frames > 0 means the window was occluded and the run is not valid. Not a test: a tool.

const DUNGEON_SCENE := preload("res://features/dungeon/run/dungeon_run.tscn")
const WARMUP_SECONDS := 1.0
## Walk pattern: (direction, seconds). Small loop around the spawn so no fight starts.
const PATTERN: Array = [[&"move_right", 0.8], [&"move_up", 0.6], [&"move_left", 1.6], [&"move_down", 0.6], [&"move_right", 0.8]]

var _seconds: float = 8.0
var _rooms: PackedStringArray = ["abyss_edge_room", "prologue_room"]
var _shot_dir: String = ""
var _hide: String = ""


func _ready() -> void:
	var rooms: PackedStringArray = []
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a == "--novsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		elif a.begins_with("--hide="):
			_hide = a.trim_prefix("--hide=")
		elif a.begins_with("--shot="):
			_shot_dir = a.trim_prefix("--shot=")
		elif a.is_valid_float():
			_seconds = a.to_float()
		else:
			rooms.append(a)
	if not rooms.is_empty():
		_rooms = rooms
	_run.call_deferred()


func _run() -> void:
	# Keep the window in front: an occluded macOS window stops drawing and the numbers mean nothing.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground()
	print("BENCH renderer=%s driver=%s adapter=%s vsync=%d window=%s physics_hz=%d interp=%s" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(), DisplayServer.window_get_vsync_mode(),
		DisplayServer.window_get_size(), Engine.physics_ticks_per_second,
		ProjectSettings.get_setting("physics/common/physics_interpolation", false)])
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var dungeon: DungeonRun = DUNGEON_SCENE.instantiate()
	add_child(dungeon)
	await get_tree().process_frame
	var world: RoomWorld = dungeon.get_world()
	var run: RunState = dungeon.get_run()
	var node: MapNodeData = run.get_current_node()
	var next_nodes: Array[MapNodeData] = run.map.get_next_nodes(node.id)
	print("BENCH viewport=%s scale_3d=%.2f msaa=%d" % [get_viewport().get_visible_rect().size,
		get_viewport().scaling_3d_scale, get_viewport().msaa_3d])
	for room: String in _rooms:
		var layout: PackedScene = load("res://data/dungeon/unique_rooms/%s.tscn" % room)
		var t0: int = Time.get_ticks_usec()
		world.load_room(layout, node, next_nodes, dungeon.settings)
		var load_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		world.set_exploring(true)
		if not _hide.is_empty():
			_hide_class(world, _hide)
		# First frames after the swap: instancing, texture uploads, shader compiles.
		var first: PackedFloat32Array = []
		var last: int = Time.get_ticks_usec()
		for i: int in 5:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			first.append((now - last) / 1000.0)
			last = now
		await _measure(room, world, load_ms, first)
	get_tree().quit()


func _measure(room: String, world: RoomWorld, load_ms: float, first: PackedFloat32Array) -> void:
	var cam: Camera3D = world.get_camera()
	var witch: Node3D = world.get_witch()
	var dts: PackedFloat32Array = []
	var screen_steps: PackedFloat32Array = []
	var sums: Dictionary = {}
	var monitors: Dictionary = {
		"draw_calls": Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME,
		"objects": Performance.RENDER_TOTAL_OBJECTS_IN_FRAME,
		"primitives": Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME,
		"physics_ms": Performance.TIME_PHYSICS_PROCESS,
	}
	for k: String in monitors:
		sums[k] = 0.0
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var prev_screen := Vector2.INF
	var prev_step := Vector2.INF
	var pattern_i: int = 0
	var pattern_left: float = PATTERN[0][1]
	var warm: bool = true
	var hidden_frames: int = 0
	var render_cpu: float = 0.0
	Input.action_press(PATTERN[0][0])
	while true:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var dt: float = (now - last) / 1000.0
		last = now
		pattern_left -= dt / 1000.0
		if pattern_left <= 0.0:
			Input.action_release(PATTERN[pattern_i][0])
			pattern_i = (pattern_i + 1) % PATTERN.size()
			pattern_left = PATTERN[pattern_i][1]
			Input.action_press(PATTERN[pattern_i][0])
		var elapsed: float = (now - start) / 1_000_000.0
		if warm:
			if dt > 50.0:
				print("BENCH warmup-spike room=%s t=%.2fs dt=%.1fms" % [room, elapsed, dt])
			if elapsed >= WARMUP_SECONDS:
				warm = false
				start = now
			continue
		if elapsed >= _seconds:
			break
		dts.append(dt)
		if not DisplayServer.window_can_draw():
			hidden_frames += 1
		if dt > 50.0:
			print("BENCH spike room=%s t=%.2fs dt=%.1fms witch=%s" % [room, elapsed, dt, witch.global_position])
		for k: String in monitors:
			sums[k] += Performance.get_monitor(monitors[k])
		var vp_rid: RID = get_viewport().get_viewport_rid()
		render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		var screen: Vector2 = cam.unproject_position(witch.global_position)
		if prev_screen.is_finite():
			var step: Vector2 = screen - prev_screen
			if prev_step.is_finite():
				screen_steps.append((step - prev_step).length())
			prev_step = step
		prev_screen = screen
	Input.action_release(PATTERN[pattern_i][0])
	if not _shot_dir.is_empty():
		world.teleport_witch(world.get_layout().get_spawn_position())
		for i: int in 10:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shot_dir, room])
	var sorted: PackedFloat32Array = dts.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var total: float = 0.0
	for d: float in sorted:
		total += d
	var avg: float = total / n
	var jerk: float = 0.0
	for s: float in screen_steps:
		jerk += s
	jerk /= maxf(screen_steps.size(), 1)
	var over_20: int = 0
	for d: float in sorted:
		if d > 20.0:
			over_20 += 1
	print("BENCH room=%s frames=%d fps=%.1f avg=%.2fms p50=%.2f p95=%.2f p99=%.2f max=%.2f >20ms=%d jerk_px=%.2f load=%.1fms first5=%s draw=%.0f objects=%.0f prims=%.0f physics=%.2fms static_mem=%.1fMB hidden_frames=%d render_cpu=%.2fms" % [
		room, n, 1000.0 / avg, avg, sorted[n / 2], sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[n - 1], over_20,
		jerk, load_ms, Array(first).map(func(v: float) -> String: return "%.1f" % v),
		sums["draw_calls"] / n, sums["objects"] / n, sums["primitives"] / n,
		sums["physics_ms"] / n * 1000.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, hidden_frames, render_cpu / n])


func _hide_class(node: Node, cls: String) -> void:
	for child: Node in node.get_children(true):
		if child.get_class() == cls and child is Node3D:
			(child as Node3D).visible = false
		_hide_class(child, cls)
