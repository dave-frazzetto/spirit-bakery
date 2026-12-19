extends Node
## Smoke test for an EXPORTED build (run from a .pck, see scripts/smoke_pack.sh): the debug menu's "Skip to first
## generated room" must end in a dungeon run with a stitched room. Catches what only breaks once the project is packed
## (a web export once dropped the roles of every room section, so no room could be built). Exit code 0 = fine.

const WAIT_FRAMES := 180


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: _finish(false, "timeout"))
	_run.call_deferred()


func _run() -> void:
	SceneRouter.set_host(self)
	SceneRouter.goto(&"debug_menu")
	for i: int in 30:
		await get_tree().process_frame
	var menu: Node = SceneRouter.current_scene_node
	var button: Button = menu.get_node_or_null("%SkipToRoomButton") as Button
	if button == null:
		_finish(false, "no skip button")
		return
	button.pressed.emit()
	for i: int in WAIT_FRAMES:
		await get_tree().process_frame
	var run: Node = SceneRouter.current_scene_node
	var seed_value: int = int(run.call("get_room_seed")) if run != null and run.has_method("get_room_seed") else -2
	var ok: bool = SceneRouter.current_scene_id == &"dungeon" and seed_value >= 0
	_finish(ok, "scene=%s room_seed=%d" % [SceneRouter.current_scene_id, seed_value])


func _finish(ok: bool, detail: String) -> void:
	print("PACK_SMOKE %s: %s" % ["ok" if ok else "FAILED", detail])
	get_tree().quit(0 if ok else 1)
