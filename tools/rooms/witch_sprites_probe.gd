extends Node
## Screenshot probe for the witch's drawn frames (tools/web_shots, runs invisibly in a web build): her eight directions
## standing and walking in the abyss edge room, a staged depth fight and a flat-row one, the bakery and the shop front.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/witch_sprites_probe.gd <png prefix> 1920x1080

var host: Node


func run() -> void:
	var world: RoomWorld = await _open()
	var witch: WorldWitch = world.get_witch()
	var obi: WorldObi = world.get_obi()
	world.set_exploring(false)
	obi.visible = false
	var height: float = witch.get_visual().get_block_height()
	print("height %.3f m, witch y %.3f" % [height, witch.global_position.y])
	for direction: int in Facing8.Dir.size():
		witch.face(direction as Facing8.Dir)
		await _seconds(0.25)
		await host.shot("idle_%d_%s" % [direction, Facing8.Dir.find_key(direction).to_lower()])
	# Walking with the real input, every direction.
	for actions: Array in [[&"move_down"], [&"move_right", &"move_down"], [&"move_right"], [&"move_right", &"move_up"],
			[&"move_up"], [&"move_left", &"move_up"], [&"move_left"], [&"move_left", &"move_down"]]:
		var from: Vector3 = witch.global_position
		world.set_exploring(true)
		for action: StringName in actions:
			Input.action_press(action)
		await _seconds(0.3)
		var visual: PlaceholderBillboard = witch.get_visual()
		print("walk %s: facing %s, anim %s, scale %.2f" % [actions, Facing8.Dir.find_key(witch.get_facing()),
				visual.idle_animation, visual.animation_speed_scale])
		await host.shot("walk_%d_%s" % [witch.get_facing(), Facing8.Dir.find_key(witch.get_facing()).to_lower()])
		# Two keys let go a few frames apart: a diagonal must stay a diagonal.
		for action: StringName in actions:
			Input.action_release(action)
			await get_tree().physics_frame
			await get_tree().physics_frame
		await _seconds(0.3)
		print("after: facing %s, anim %s" % [Facing8.Dir.find_key(witch.get_facing()), visual.idle_animation])
		world.set_exploring(false)
		world.teleport_witch(from)
	obi.visible = true
	await _fight(world, "fight_depth")
	var layout: FightLayoutSettings = (world.fight_layout as FightLayoutSettings).duplicate() as FightLayoutSettings
	layout.depth_enabled = false
	world = await _open()
	world.fight_layout = layout
	await _fight(world, "fight_row")
	for scene: StringName in [&"bakery", &"shop_front"]:
		SceneRouter.goto(scene)
		await _seconds(1.5)
		SceneRouter.current_scene_node.get_witch().face(Facing8.Dir.FRONT_LEFT)
		await _seconds(0.2)
		await host.shot(String(scene))
	GameState.start_new_game()
	SceneRouter.goto(&"prologue", {})
	await _seconds(4.0)
	await host.shot("prologue")


func _fight(world: RoomWorld, shot_name: String) -> void:
	var enemy: WorldEnemy = world.get_enemies()[0]
	world.set_exploring(true)
	world.teleport_witch(enemy.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 2.5))
	world.get_camera().snap()
	world.trigger_encounter(enemy)
	await _seconds(5.0)
	var witch: WorldWitch = world.get_witch()
	print("%s: variant %d, facing %s, anim %s" % [shot_name, world.get_fight_variant(),
			Facing8.Dir.find_key(witch.get_facing()), witch.get_visual().idle_animation])
	await host.shot(shot_name)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _open() -> RoomWorld:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {})
	await _seconds(0.3)
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	world.enemies_move = false
	await _seconds(0.8)
	return world
