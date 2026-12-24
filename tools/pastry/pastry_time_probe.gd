extends Node
## Screenshot probe for Pastry Time's timing bars and its results (tools/web_shots, runs invisibly in a web build): a
## three-slot plan (Plain Bun, Toad-eye Tart, Dream Cake), each bar held at a chosen place and pressed there (Perfect,
## Good, Jinxed), then the results screen.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/pastry/pastry_time_probe.gd <png prefix> 1920x1080

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	var book: RecipeBook = DayCycle.book()
	var by_id: Dictionary = {}
	for recipe: RecipeData in book.recipes:
		by_id[recipe.id] = recipe
	var slots: Array[PlanSlot] = [PlanSlot.new(by_id[&"plain_bun"], 3), PlanSlot.new(by_id[&"frog_eye_tart"], 2),
		PlanSlot.new(by_id[&"dream_cake"], 1)]
	GameState.pending_shift = ShiftPlan.new(slots)
	SceneRouter.goto(&"pastry_time")
	var scene: PastryTimeScene = null
	for i: int in 200:
		await get_tree().process_frame
		scene = SceneRouter.current_scene_node as PastryTimeScene
		if scene != null and scene.is_node_ready():
			break
	await _seconds(0.6)
	await host.shot("0_title")
	scene.skip_to_bars()
	# Each bar: wait for its pointer, hold it at a place, shoot, press there, shoot the pop.
	var targets: Array[Array] = [[0.5, "1_bun"], [0.795, "2_tart"], [0.93, "3_cake"]]
	for i: int in targets.size():
		while scene.current_index() != i or scene.get_bar_state() != PastryTimeScene.BarState.SWEEP:
			await get_tree().process_frame
		await _seconds(0.05)
		var bar: TimingBarData = scene.settings.bar_for(scene.get_plan().slots[i].recipe)
		scene.hold_pointer_at(TimingBar.time_at(bar, targets[i][0]))
		await _seconds(0.3)
		await host.shot(targets[i][1] + "_bar")
		scene.press()
		scene.set_process(true)
		await _seconds(0.4)
		await host.shot(targets[i][1] + "_pop")
	for i: int in 300:
		await get_tree().process_frame
		if SceneRouter.current_scene_node is ShiftResultsScene:
			break
	await _seconds(4.0)
	await host.shot("4_results")
