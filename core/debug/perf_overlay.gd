extends CanvasLayer
## PerfOverlay autoload: a speed readout in the top-left corner, to measure the game on a real phone. Only with `?perf=1`
## in the address of the web build (or `-- --perf` on the command line); otherwise it removes itself at launch.
##
## Averages over half a second. "scripts": the game's code in a frame, "draw": handing the frame to the graphics driver,
## "rest": everything else (waiting for the GPU or the screen, sound, the browser). A high "rest" below 60 fps means the
## phone cannot draw the picture in time; high "scripts" or "draw" mean the processor is the limit.

const REFRESH_SECONDS := 0.5

var _label: Label
var _elapsed: float = 0.0
var _frames: int = 0
var _worst_ms: float = 0.0
var _scripts_ms: float = 0.0
var _draw_ms: float = 0.0
var _last_usec: int = 0
var _frame_start_usec: int = 0
var _draw_start_usec: int = 0


func _ready() -> void:
	if not _is_asked_for():
		queue_free()
		return
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	# First of all nodes, so the time from here to the drawing is the time of every other script.
	process_priority = -4096
	_label = Label.new()
	_label.theme_type_variation = &"TextSmall"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(24, 120)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.65)
	back.set_content_margin_all(10.0)
	_label.add_theme_stylebox_override(&"normal", back)
	add_child(_label)
	RenderingServer.frame_pre_draw.connect(_on_draw_started)
	RenderingServer.frame_post_draw.connect(_on_draw_finished)


static func _is_asked_for() -> bool:
	if OS.get_cmdline_user_args().has("--perf"):
		return true
	return OS.has_feature("web") \
			and bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('perf') === '1'", true))


func _process(_delta: float) -> void:
	_frame_start_usec = Time.get_ticks_usec()
	if _last_usec > 0:
		var frame_ms: float = (_frame_start_usec - _last_usec) / 1000.0
		_elapsed += frame_ms / 1000.0
		_frames += 1
		_worst_ms = maxf(_worst_ms, frame_ms)
	_last_usec = _frame_start_usec
	if _elapsed >= REFRESH_SECONDS:
		_show()
		_elapsed = 0.0
		_frames = 0
		_worst_ms = 0.0
		_scripts_ms = 0.0
		_draw_ms = 0.0


func _on_draw_started() -> void:
	_draw_start_usec = Time.get_ticks_usec()
	_scripts_ms += (_draw_start_usec - _frame_start_usec) / 1000.0


func _on_draw_finished() -> void:
	_draw_ms += (Time.get_ticks_usec() - _draw_start_usec) / 1000.0


func _show() -> void:
	var frame: float = _elapsed * 1000.0 / _frames
	var scripts: float = _scripts_ms / _frames
	var draw: float = _draw_ms / _frames
	var size: Vector2i = DisplayServer.window_get_size()
	_label.text = "%d fps   average %.1f ms   worst %.0f ms\nscripts %.1f   draw %.1f   rest %.1f ms\n%d draws   %dx%d   3D at %d%%" % [
		roundi(1000.0 / frame), frame, _worst_ms, scripts, draw, maxf(frame - scripts - draw, 0.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), size.x, size.y,
		roundi(get_tree().root.scaling_3d_scale * 100.0)]
