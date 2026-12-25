extends Node
## Screenshot probe for Pastry Time's bakes and its results (tools/web_shots, runs invisibly in a web build): a
## three-slot plan (Plain Bun, Toad-eye Tart, Dream Cake), each bake held at chosen levels (the first two baked, the
## last jinxed), then the results screen.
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
	scene.skip_to_bakes()
	# Each bake: wait until it is live, pin its gauges and run the ring part way, shoot, finish it, shoot the pop.
	var names: Array[String] = ["1_bun", "2_tart", "3_cake"]
	for i: int in names.size():
		while scene.current_index() != i or scene.get_bake_state() != PastryTimeScene.BakeState.BAKING:
			await get_tree().process_frame
		var bake: CauldronBakeData = scene.settings.bake_for(scene.get_plan().slots[i].recipe)
		var jinx: bool = i == 2
		var heat: float = 95.0 if jinx else (bake.heat_zone_start + bake.heat_zone_end) * 0.5
		scene.hold_levels(heat, (bake.stir_zone_start + bake.stir_zone_end) * 0.5)
		scene.step_bake(scene.settings.jinx_grace_sec * 0.5 if jinx else bake.charge_seconds * 0.6)
		await _seconds(0.3)
		await host.shot(names[i] + "_bake")
		scene.step_bake(bake.charge_seconds)
		await _seconds(0.4)
		await host.shot(names[i] + "_pop")
	for i: int in 300:
		await get_tree().process_frame
		if SceneRouter.current_scene_node is ShiftResultsScene:
			break
	await _seconds(4.0)
	await host.shot("4_results")
