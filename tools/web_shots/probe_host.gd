extends Node
## Main scene of a screenshot build (see build.sh): compiles the probe script the page put in window.__probe and runs it.
## A probe extends Node, has `var host: Node` and `func run() -> void` (may await), and calls `await host.shot("name")`.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start.call_deferred()


func _start() -> void:
	# Out of the current scene, so the probe survives scene changes through SceneRouter.
	var tree: SceneTree = get_tree()
	tree.current_scene = null
	var code := GDScript.new()
	code.source_code = str(JavaScriptBridge.eval("window.__probe || ''", true))
	var err: Error = code.reload()
	if err != OK:
		JavaScriptBridge.eval("window.__done='COMPILE ERROR %d'" % err, true)
		return
	var probe := Node.new()
	probe.set_script(code)
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	probe.set(&"host", self)
	add_child(probe)
	await probe.call(&"run")
	JavaScriptBridge.eval("window.__done='ok'", true)


## Saves what is on screen as <prefix><shot_name>.png.
func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var png: String = Marshalls.raw_to_base64(get_viewport().get_texture().get_image().save_png_to_buffer())
	JavaScriptBridge.eval("window.__out.push(['%s','%s'])" % [shot_name, png], true)
