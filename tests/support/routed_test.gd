class_name RoutedTest
extends GutTest
## Base class for integration tests that drive real scenes through SceneRouter.
## Routed scenes are parented under a host node owned by the test, so the GUT
## runner is never freed. Dialogue is skipped instantly.

var host: Node


func before_each() -> void:
	host = Node.new()
	host.name = "RoutedHost"
	add_child(host)
	SceneRouter.set_host(host)
	DialogueManager.skip_all = true
	GameState.start_new_game()


func after_each() -> void:
	SceneRouter.set_host(null)
	DialogueManager.skip_all = false
	host.queue_free()
	await wait_physics_frames(2)


## Routes to [param scene_id] and waits until the scene is current.
func route(scene_id: StringName, payload: Dictionary = {}) -> Node:
	SceneRouter.goto(scene_id, payload)
	return await wait_for_scene(scene_id)


## Waits (max ~3 s) until SceneRouter reports [param scene_id] as current.
func wait_for_scene(scene_id: StringName, max_frames: int = 180) -> Node:
	for i: int in max_frames:
		if SceneRouter.current_scene_id == scene_id and not SceneRouter.is_changing() and is_instance_valid(SceneRouter.current_scene_node) and SceneRouter.current_scene_node.is_node_ready():
			return SceneRouter.current_scene_node
		await get_tree().process_frame
	fail_test("Timed out waiting for scene '%s' (current: '%s')" % [scene_id, SceneRouter.current_scene_id])
	return null


## Presses the Button with unique name [param button_name] in [param scene].
func press(scene: Node, button_name: String) -> void:
	var button: BaseButton = scene.get_node("%" + button_name) as BaseButton
	assert_not_null(button, "button %s exists" % button_name)
	if button != null:
		assert_false(button.disabled, "button %s is enabled" % button_name)
		button.pressed.emit()
