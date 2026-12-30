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
	# Story beats: no queue or run-scoped once record left over from another test.
	StoryDirector.cancel()
	StoryDirector.clear_run_records()


func after_each() -> void:
	SceneRouter.set_host(null)
	DialogueManager.skip_all = false
	host.queue_free()
	await wait_physics_frames(2)


## The shop's onboarding counts as seen: Obi's tours would freeze the cafe until somebody clicks them away.
func see_shop_onboarding() -> void:
	for flag: StringName in [ShopOnboarding.OPEN_FLAG, ShopOnboarding.SERVE_FLAG, ShopOnboarding.COUNTER_FLAG,
			ShopOnboarding.SLEEP_FLAG]:
		GameState.set_flag(flag)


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


## New Game starts the prologue: waits for it, skips it (instant fade, as its Skip button would) and waits
## until the router has switched to the intro. With dialogue skipped the intro may hand over to the bakery
## within a frame, so this watches the switch instead of the current scene. True once the intro was routed to.
func pass_prologue(max_frames: int = 180) -> bool:
	var prologue: DungeonRun = await wait_for_scene(&"prologue") as DungeonRun
	if prologue == null:
		return false
	var routed: Array[StringName] = []
	var record: Callable = func(id: StringName) -> void: routed.append(id)
	SceneRouter.scene_changed.connect(record)
	prologue.instant = true
	prologue.skip_prologue()
	for i: int in max_frames:
		if routed.has(&"intro"):
			break
		await get_tree().process_frame
	SceneRouter.scene_changed.disconnect(record)
	if not routed.has(&"intro"):
		fail_test("The prologue did not hand over to the intro (routed: %s)" % [routed])
	return routed.has(&"intro")


## The timelines the beats in data/story would play for [param trigger] with [param context] on a fresh game (no
## story flag or run record set). Lets flow tests expect lines without pinning timeline names.
static func story_timelines(trigger: StringName, context: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for beat: StoryBeat in BeatSelector.select(trigger, context, StoryBeatLibrary.load_beats(), StoryFacts.new()):
		out.append_array(beat.timelines())
	return out


## Presses the Button with unique name [param button_name] in [param scene].
func press(scene: Node, button_name: String) -> void:
	var button: BaseButton = scene.get_node("%" + button_name) as BaseButton
	assert_not_null(button, "button %s exists" % button_name)
	if button != null:
		assert_false(button.disabled, "button %s is enabled" % button_name)
		button.pressed.emit()
