extends Node
## Screenshot probe for Pastry Time (tools/web_shots, runs invisibly in a web build): a three-slot plan (Plain Bun,
## Toad-eye Tart, Dream Cake) with the gauges held at chosen levels, then the results screen, clean and with a jinxed
## slot. Shots: both gauges low at the start; both in their zone with the ring half full; heat in the jinx range mid-grace
## with the green bleeding in; the "Jinxed!" pop; the "Baked!" pop; the two results screens. Add ?touch=1 for the pads.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/pastry/pastry_time_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	GameState.set_flag(StoryFacts.FIRST_PASTRY_STORY_FLAG)
	var by_id: Dictionary = {}
	for recipe: RecipeData in DayCycle.book().recipes:
		by_id[recipe.id] = recipe
	var slots: Array[PlanSlot] = [PlanSlot.new(by_id[&"plain_bun"], 3), PlanSlot.new(by_id[&"frog_eye_tart"], 2),
		PlanSlot.new(by_id[&"dream_cake"], 1)]
	GameState.pending_shift = ShiftPlan.new(slots)
	var scene: PastryTimeScene = await _open_pastry_time()
	await _seconds(0.6)
	await host.shot("0_title")
	scene.skip_to_bakes()

	# 1: the Plain Bun: both low, then both in the zone, then baked.
	var bake: CauldronBakeData = await _wait_bake(scene, 0)
	scene.hold_levels(bake.heat_zone_start * 0.45, bake.stir_zone_start * 0.45)
	await _seconds(0.3)
	await host.shot("a_low")
	scene.hold_levels(_mid_heat(bake), _mid_stir(bake))
	scene.step_bake(bake.charge_seconds * 0.55)
	await _seconds(0.5)
	await host.shot("b_in_zone")
	scene.step_bake(bake.charge_seconds)
	await _seconds(0.12)
	await host.shot("e0_flash")
	await _seconds(0.35)
	await host.shot("e_baked")

	# 2: the tart: draining ring (stir slipped out), then baked quietly.
	bake = await _wait_bake(scene, 1)
	scene.hold_levels(_mid_heat(bake), _mid_stir(bake))
	scene.step_bake(bake.charge_seconds * 0.7)
	scene.hold_levels(_mid_heat(bake), bake.stir_zone_start * 0.6)
	scene.step_bake(0.3)
	await _seconds(0.4)
	await host.shot("b2_draining")
	scene.hold_levels(_mid_heat(bake), _mid_stir(bake))
	scene.step_bake(bake.charge_seconds)

	# 3: the cake: heat too high, mid-grace and nearly full, then jinxed.
	bake = await _wait_bake(scene, 2)
	scene.hold_levels(_mid_heat(bake), _mid_stir(bake))
	scene.step_bake(bake.charge_seconds * 0.5)
	scene.hold_levels((bake.heat_jinx_start + bake.heat_jinx_end) * 0.5, _mid_stir(bake))
	scene.step_bake(scene.settings.jinx_grace_sec * 0.5)
	await _seconds(0.7)
	await host.shot("c_jinx_mid")
	scene.step_bake(scene.settings.jinx_grace_sec * 0.4)
	await _seconds(0.7)
	await host.shot("c2_jinx_late")
	scene.step_bake(scene.settings.jinx_grace_sec)
	await _seconds(0.3)
	await host.shot("d_jinxed")
	await _results("f_results_jinxed")

	# The same screen after a clean shift.
	GameState.pending_shift = ShiftPlan.new(slots)
	scene = await _open_pastry_time()
	scene.finish_instantly([])
	await _results("f_results_clean")


func _open_pastry_time() -> PastryTimeScene:
	SceneRouter.goto(&"pastry_time")
	var scene: PastryTimeScene = null
	for i: int in 200:
		await get_tree().process_frame
		scene = SceneRouter.current_scene_node as PastryTimeScene
		if scene != null and scene.is_node_ready():
			break
	return scene


func _wait_bake(scene: PastryTimeScene, index: int) -> CauldronBakeData:
	while scene.current_index() != index or scene.get_bake_state() != PastryTimeScene.BakeState.BAKING:
		await get_tree().process_frame
	return scene.settings.bake_for(scene.get_plan().slots[index].recipe)


func _results(shot_name: String) -> void:
	for i: int in 400:
		await get_tree().process_frame
		if SceneRouter.current_scene_node is ShiftResultsScene:
			break
	await _seconds(5.5)
	await host.shot(shot_name)


func _mid_heat(bake: CauldronBakeData) -> float:
	return (bake.heat_zone_start + bake.heat_zone_end) * 0.5


func _mid_stir(bake: CauldronBakeData) -> float:
	return (bake.stir_zone_start + bake.stir_zone_end) * 0.5
