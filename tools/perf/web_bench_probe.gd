extends "res://tools/rooms/dungeon_scenery_probe.gd"
## The game's side of the web benchmark (tools/perf/web_bench.mjs, which explains the use): stages a scene, times the
## parts of each frame and turns the "switches" of tools/perf/switches.json off and on. Not a screenshot probe of its own.
##
## web_bench.mjs calls [method _on_command] through `window.sbBench('{"op": ...}')` and reads `window.__reply`:
## - stage {scene}: opens one of the `_stage_*` scenes below, always with the same seeds and camera.
## - hold: keeps what would run out while measuring (the shop's shift clock); says whether the scene is still valid.
## - off {switch}, on: applies a switch / puts everything back as it was. off says how many nodes it touched.
## - start, stop: record the parts of each frame, in milliseconds.
## - info: what the scene holds (draw calls, scripts that run every frame, lights, viewports, shaders).
## - shot {name}, quit.
## - warm_up: what the game draws behind its boot notice; hitch {name}: runs one `_hitch_*` action, for the long frames in it.
##
## To add a scene: write `_stage_<name>()` (and `_valid_<name>() -> bool` if it can end by itself).

const FOES: Array[String] = ["giant_toad", "fluffy_armadillo", "giant_bat", "floating_eye"]
const FOREVER := 1.0e9
## What makes a view of a room busy: class -> weight, for [method _busy_place].
const BUSY: Dictionary[String, float] = {"WorldEnemy": 4.0, "GatheringSpot": 2.0, "OmniLight3D": 2.0, "GlowSprite": 2.0,
		"InteractionStar": 1.0, "ExitDoor": 2.0}
## Half of the ground the exploring camera shows round the witch, in metres.
const VIEW_HALF := Vector2(7.0, 4.5)

var _window: JavaScriptObject
var _callback: JavaScriptObject
var _scene: String = ""
var _shop: ShopFront
var _undo: Array[Callable] = []
## Nodes the running switch hid or stopped: [node, property, value it was given].
var _held: Array[Array] = []
## Shaders made for the "shader" switches, by code: compiled once.
var _made_shaders: Dictionary[String, Shader] = {}
var _recording: bool = false
var _walking: bool = false
## Physics steps since the witch began to walk ([method _stage_walk1]).
var _walk_steps: int = 0
var _physics_at: int = 0
var _process_at: int = 0
var _draw_at: int = 0
var _times: Dictionary[String, PackedFloat32Array] = {}


func run() -> void:
	_window = JavaScriptBridge.get_interface("window")
	_callback = JavaScriptBridge.create_callback(_on_command)
	get_tree().physics_frame.connect(func() -> void: _physics_at = Time.get_ticks_usec())
	get_tree().process_frame.connect(func() -> void: _process_at = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func() -> void: _draw_at = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_on_frame_drawn)
	_window.sbBench = _callback
	while true:
		await get_tree().process_frame


## Half a second to the left, as long back.
func _physics_process(_delta: float) -> void:
	if not _walking:
		return
	var left: bool = _walk_steps % 60 < 30
	_walk_steps += 1
	Input.action_press(&"move_left" if left else &"move_right")
	Input.action_release(&"move_right" if left else &"move_left")


func _on_frame_drawn() -> void:
	if not _recording:
		return
	var now: int = Time.get_ticks_usec()
	if _physics_at > 0:
		_times["physics"].append((_process_at - _physics_at) / 1000.0)
	_times["process"].append((_draw_at - _process_at) / 1000.0)
	_times["draw"].append((now - _draw_at) / 1000.0)
	_physics_at = 0


func _on_command(args: Array) -> void:
	var command: Dictionary = JSON.parse_string(str(args[0])) as Dictionary
	var reply: Dictionary = {}
	match str(command.get("op", "")):
		"stage":
			reply = await _stage(str(command["scene"]))
		"hold":
			reply = {"valid": _hold()}
		"off":
			reply = _switch_off(command["switch"] as Dictionary)
		"on":
			reply = {"undone_by_game": _switch_on()}
		"start":
			_times = {"physics": PackedFloat32Array(), "process": PackedFloat32Array(), "draw": PackedFloat32Array()}
			_recording = true
		"stop":
			_recording = false
			for part: String in _times:
				reply[part] = Array(_times[part])
		"info":
			reply = await _info()
		"warm_up":
			reply = await _warm_up()
		"hitch":
			reply = await _hitch(str(command["name"]))
		"shot":
			await host.shot(str(command["name"]))
		_:
			reply = {"error": "unknown command %s" % command}
	_window.__reply = JSON.stringify(reply)


#region Scenes
func _stage(scene_name: String) -> Dictionary:
	_switch_on()
	if _walking:
		_walking = false
		_walk_steps = 0
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
	_scene = scene_name
	_shop = null
	seed(RUN_SEED)
	if not has_method("_stage_" + scene_name):
		return {"error": "no scene %s" % scene_name}
	await call("_stage_" + scene_name)
	_hold()
	await _seconds(1.0)
	return {"scene": scene_name}


## False once the scene ended by itself: web_bench.mjs then stages it again.
func _hold() -> bool:
	return bool(call("_valid_" + _scene)) if has_method("_valid_" + _scene) else true


func _go(id: StringName, payload: Dictionary = {}) -> Node:
	SceneRouter.goto(id, payload)
	for i: int in 600:
		await get_tree().process_frame
		if SceneRouter.current_scene_id == id and not SceneRouter.is_changing() and SceneRouter.current_scene_node != null \
				and SceneRouter.current_scene_node.is_node_ready():
			break
	return SceneRouter.current_scene_node


func _explore(level: int) -> RoomWorld:
	var payload: Dictionary = {DungeonRun.KEY_MAP_SEED: RUN_SEED}
	if level > 1:
		payload[SceneRouter.KEY_SKIP_TO_LEVEL] = level
	var world: RoomWorld = await _open(payload)
	_let_them_wander(world)
	print("explore level %d: biome %s, %d enemies" % [level, world.get_biome().id if world.get_biome() != null else &"none",
			world.get_enemies().size()])
	return world


## Enemies stray round their homes as in play, but never chase the witch or start a fight.
func _let_them_wander(world: RoomWorld) -> void:
	world.get_rules().grace_seconds = FOREVER
	world.get_rules().start_grace()
	world.enemies_move = true


func _stand(world: RoomWorld, at: Vector3) -> void:
	world.teleport_witch(at)
	world.get_camera().snap()
	print("the witch stands at %s" % at)


## The place on the floor, near an enemy or a spot, that shows the most moving and glowing things.
func _busy_place(world: RoomWorld) -> Vector3:
	var things: Array[Vector3] = []
	var weights: Array[float] = []
	for node: Node in _all_nodes(world):
		for kind: String in BUSY:
			if _is_a(node, kind) and (node as Node3D).is_visible_in_tree():
				things.append((node as Node3D).global_position)
				weights.append(BUSY[kind])
	var floors: Array[Rect2] = _floor_rects(world)
	var best: Vector3 = world.get_witch().global_position
	var most: float = 0.0
	for thing: Vector3 in things:
		for offset: Vector3 in [Vector3(0, 0, 2.5), Vector3(-2.5, 0, 0), Vector3(2.5, 0, 0)]:
			var at: Vector3 = thing * Vector3(1, 0, 1) + offset
			if not floors.any(func(r: Rect2) -> bool: return r.grow(-1.0).has_point(Vector2(at.x, at.z))):
				continue
			var seen: float = 0.0
			for i: int in things.size():
				if absf(things[i].x - at.x) < VIEW_HALF.x and absf(things[i].z - at.z) < VIEW_HALF.y:
					seen += weights[i]
			if seen > most:
				most = seen
				best = at
	return best


func _stage_explore1() -> void:
	var world: RoomWorld = await _explore(1)
	_stand(world, _busy_place(world))


## The first room with the witch walking to and fro with the real input: the camera moves, so nothing stands still.
func _stage_walk1() -> void:
	await _stage_explore1()
	_walking = true


func _stage_explore2() -> void:
	var world: RoomWorld = await _explore(2)
	_stand(world, _busy_place(world))


func _stage_explore4() -> void:
	var world: RoomWorld = await _explore(4)
	_stand(world, _busy_place(world))


func _stage_explore6() -> void:
	var world: RoomWorld = await _explore(6)
	_stand(world, _busy_place(world))


func _stage_boss() -> void:
	var world: RoomWorld = await _explore(7)
	_stand(world, _boss_or_first(world).global_position * Vector3(1, 0, 1) + Vector3(0, 0, 4.2))


## Four enemies staged in depth, waiting for the player's first card (as tools/web_shots/sweep/fight4_probe.gd).
func _stage_fight4() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true, DungeonRun.KEY_MAP_SEED: RUN_SEED})
	GameState.set_flag(MoonlightOnboarding.FLAG)
	var foes: Array[EnemyData] = []
	for id: String in FOES:
		foes.append(load("res://data/enemies/%s.tres" % id) as EnemyData)
	# All of them a moment before the fight: its fade notes the nodes of every enemy, and a new encounter frees the old ones.
	for enemy: WorldEnemy in world.get_enemies():
		var encounter := EncounterData.new()
		encounter.enemies = foes
		enemy.encounter = encounter
	await _seconds(0.1)
	var picked: WorldEnemy = world.get_enemies()[0]
	for enemy: WorldEnemy in world.get_enemies():
		if world.plan_fight(enemy).is_depth():
			picked = enemy
			break
	world.get_rules().tick(100.0)
	world.trigger_encounter(picked)
	var run_node := SceneRouter.current_scene_node as DungeonRun
	for i: int in 900:
		await get_tree().process_frame
		var scene := run_node.get_combat_overlay() as CombatScene
		if scene != null and not scene.is_animating() and scene.modulate.a > 0.99:
			break
	await _seconds(2.0)


func _stage_bakery() -> void:
	_prepare()
	GameState.set_flag(BookTabs.TOUR_FLAG)
	await _go(&"bakery")
	await _seconds(2.0)


## The spell book on its recipes, every ingredient in the pantry and every recipe known.
func _stage_book() -> void:
	_prepare()
	GameState.set_flag(BookTabs.TOUR_FLAG)
	RecipeDiscovery.discover_all_quietly(DayCycle.book().recipes)
	BookTabs.reveal_all_quietly()
	for id: StringName in RecipeDiscovery.all_ingredients():
		GameState.add_ingredient(id, 30)
	var bakery: Node = await _go(&"bakery")
	await _seconds(1.0)
	bakery.call(&"open_table")
	await _seconds(2.5)


func _stage_grimoire() -> void:
	_prepare()
	await _go(&"grimoire")
	await _seconds(1.0)


## The overview map over the first room.
func _stage_map() -> void:
	await _explore(1)
	(SceneRouter.current_scene_node as DungeonRun).toggle_overview()
	await _seconds(1.0)


func _valid_map() -> bool:
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	return dungeon != null and dungeon.is_overview_open()


func _stage_main_menu() -> void:
	await _go(&"main_menu")
	await _seconds(2.0)


## The live bake of the fallback recipe, both gauges pinned in the middle of their zones.
func _stage_pastry_time() -> void:
	_prepare()
	var pastry := await _go(&"pastry_time") as PastryTimeScene
	pastry.skip_to_bakes()
	for i: int in 600:
		if pastry.get_bake_state() == PastryTimeScene.BakeState.BAKING:
			break
		await get_tree().process_frame
	var bake: CauldronBakeData = pastry.settings.bake_for(pastry.get_plan().slots[0].recipe)
	pastry.hold_levels((bake.heat_zone_start + bake.heat_zone_end) * 0.5, (bake.stir_zone_start + bake.stir_zone_end) * 0.5)
	await _seconds(1.0)


## A level-up over a forest room, held half way into the crystal ball: the fog still thick, the cards behind it.
func _stage_reveal() -> void:
	var world: RoomWorld = await _open({SceneRouter.KEY_SKIP_TO_GENERATED: true, DungeonRun.KEY_MAP_SEED: RUN_SEED})
	_let_them_wander(world)
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	var reveal: LevelReveal = dungeon.get_level_reveal()
	dungeon.get_run().add_bones_to_next_level(dungeon.settings)
	EventBus.game_menu_closed.emit(true)
	for i: int in 600:
		if reveal.visible:
			break
		await get_tree().process_frame
	await _seconds(0.5)
	# Stops the sequence where it is (its fog keeps drifting in _process) and poses it.
	reveal.call(&"_begin")
	reveal.call(&"_set_shown", 1.0)
	reveal.call(&"_set_zoom", 0.7)
	reveal.call(&"_set_thickness", 0.6)
	reveal.get_picker().modulate.a = 1.0


## A shift with every table taken and three guests in line at the counter; the clocks and the guests' patience are held.
func _stage_shop() -> void:
	_prepare()
	for flag: StringName in [ShopOnboarding.OPEN_FLAG, ShopOnboarding.SLEEP_FLAG, ShopOnboarding.SERVE_FLAG, ShopOnboarding.COUNTER_FLAG]:
		GameState.set_flag(flag)
	Popularity.set_value(DayCycle.bakery_settings().popularity_max)
	for recipe: RecipeData in DayCycle.book().recipes.slice(0, 5):
		GameState.add_crafted_good(recipe.id, 8)
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and upgrade.unlocks_espresso_machine:
			UpgradeShop.grant(upgrade.id)
	DayCycle.open_shop()
	_shop = await _go(&"shop_front") as ShopFront
	_shop.get_witch().global_position = Vector3(-0.4, _shop.get_witch().global_position.y, 1.2)
	_shop.open_shop()
	for i: int in 40:
		await _seconds(0.5)
		_hold()
		if _shop.get_session().counter_line().size() >= 3:
			break
	_shop.seat_guests_now()
	await _seconds(2.0)


## The floor of every number: nothing but the engine and the autoloads.
func _stage_empty() -> void:
	SceneRouter.goto(&"main_menu", {})
	await _seconds(1.5)
	(SceneRouter.current_scene_node as CanvasItem).visible = false


## The same with a 3D view that shows one small box: what drawing in 3D costs before anything is in it.
func _stage_empty_3d() -> void:
	await _stage_empty()
	var old: Node = SceneRouter.current_scene_node.get_node_or_null(^"Bench3D")
	if old == null:
		old = Node3D.new()
		old.name = &"Bench3D"
		(old as Node3D).top_level = true
		var camera := Camera3D.new()
		camera.position = Vector3(0, 0, 4)
		old.add_child(camera)
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		old.add_child(box)
		SceneRouter.current_scene_node.add_child(old)
		camera.make_current()


## The level-up's cards face up, waiting for the player's choice.
func _stage_offer() -> void:
	await _stage_reveal()
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	var offer: Array[CardData] = []
	for view: Node in _all_nodes(dungeon.get_level_reveal()):
		if view is CardView and (view as CardView).card != null and offer.size() < 3:
			offer.append((view as CardView).card)
	dungeon.get_level_reveal().show_ready(offer)
	await _seconds(1.5)


## The espresso mini game over the open shop.
func _stage_espresso() -> void:
	await _stage_shop()
	_shop.get_espresso().open(DayCycle.bakery_settings(), DayCycle.drink_menu())
	await _seconds(1.5)


## The fight with the longest sequence: fire, glow and fireworks on the column and on Obi.
func _stage_fight_juice() -> void:
	await _stage_fight4()
	var scene := (SceneRouter.current_scene_node as DungeonRun).get_combat_overlay() as CombatScene
	for node: Node in _all_nodes(scene):
		if node is SequenceJuice:
			(node as SequenceJuice).set_length(9)
	await _seconds(2.0)


func _valid_fight_juice() -> bool:
	if not _valid_fight4():
		return false
	# The fight sets the length of its own sequence again now and then.
	for node: Node in _all_nodes((SceneRouter.current_scene_node as DungeonRun).get_combat_overlay()):
		if node is SequenceJuice:
			(node as SequenceJuice).set_length(9)
	return true


func _valid_espresso() -> bool:
	return _valid_shop()


func _valid_shop() -> bool:
	if _shop == null or not is_instance_valid(_shop) or not _shop.is_session_running():
		return false
	var session: CafeSession = _shop.get_session()
	session.set(&"_time_left", session.shift_seconds() * 0.7)
	session.set(&"_counter_serving_left", 60.0)
	if session.counter_line().size() >= 3:
		session.set(&"_counter_arrival_left", 60.0)
	for guest: CafeSession.Guest in session.seated_guests():
		for bubble: CafeSession.Bubble in guest.bubbles:
			bubble.patience_left = maxf(bubble.patience_left, 60.0)
	return true


func _valid_fight4() -> bool:
	var run_node := SceneRouter.current_scene_node as DungeonRun
	return run_node != null and run_node.get_combat_overlay() != null
#endregion


#region Hitches
## What the game draws once behind its boot notice, so that a hitch here is one the player gets too.
func _warm_up() -> Dictionary:
	var warm := BootWarmUp.new()
	add_child(warm)
	await warm.run()
	warm.queue_free()
	return {}


## Runs `_hitch_<name>`: an array of [what, milliseconds since the start] marks comes back.
func _hitch(hitch_name: String) -> Dictionary:
	_marks = []
	_hitch_from = Time.get_ticks_usec()
	if not has_method("_hitch_" + hitch_name):
		return {"error": "no hitch %s" % hitch_name}
	await call("_hitch_" + hitch_name)
	_mark("end")
	return {"marks": _marks}


var _marks: Array = []
var _hitch_from: int = 0


func _mark(what: String) -> void:
	_marks.append([what, (Time.get_ticks_usec() - _hitch_from) / 1000.0])


## From the bakery into the dungeon's first room.
func _hitch_dungeon() -> void:
	_mark("open the dungeon")
	await _open({DungeonRun.KEY_MAP_SEED: RUN_SEED})


## Through a door, with the map travel, as in play. Needs the dungeon open.
func _hitch_next_room() -> void:
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	_let_them_wander(dungeon.get_world())
	_mark("walk into the door")
	dungeon.call(&"_on_door_entered", 0)
	await _seconds(0.3)
	for i: int in 2000:
		await get_tree().process_frame
		if dungeon.get_state() == DungeonRun.State.EXPLORING:
			break
	_let_them_wander(dungeon.get_world())
	_mark("exploring again")
	await _seconds(1.0)


func _hitch_fight() -> void:
	var dungeon := SceneRouter.current_scene_node as DungeonRun
	var world: RoomWorld = dungeon.get_world()
	GameState.set_flag(MoonlightOnboarding.FLAG)
	world.get_rules().grace_seconds = 0.0
	world.get_rules().tick(FOREVER * 2.0)
	_mark("touch an enemy")
	if not world.trigger_encounter(world.get_enemies()[0]):
		_mark("NO FIGHT")
	for i: int in 2000:
		await get_tree().process_frame
		var scene := dungeon.get_combat_overlay() as CombatScene
		if scene != null and not scene.is_animating() and scene.modulate.a > 0.99:
			break
	_mark("the first turn")
	await _seconds(0.5)


func _hitch_card() -> void:
	var scene := (SceneRouter.current_scene_node as DungeonRun).get_combat_overlay() as CombatScene
	for index: int in scene.get_engine().hand.size():
		_mark("play %s" % scene.get_engine().hand[index].id)
		if scene.play_hand_card(index, 0):
			break
	await _seconds(0.1)
	await scene.wait_until_idle()
	_mark("idle")
	await _seconds(0.3)


func _hitch_end_turn() -> void:
	var scene := (SceneRouter.current_scene_node as DungeonRun).get_combat_overlay() as CombatScene
	_mark("end the turn")
	scene.end_turn()
	await _seconds(0.1)
	await scene.wait_until_idle()
	await _seconds(0.3)


func _hitch_win() -> void:
	var scene := (SceneRouter.current_scene_node as DungeonRun).get_combat_overlay() as CombatScene
	_mark("win")
	scene.finish(true)
	await _seconds(6.0)


func _hitch_bakery() -> void:
	_mark("go to the bakery")
	await _stage_bakery()


func _hitch_book() -> void:
	RecipeDiscovery.discover_all_quietly(DayCycle.book().recipes)
	BookTabs.reveal_all_quietly()
	for id: StringName in RecipeDiscovery.all_ingredients():
		GameState.add_ingredient(id, 30)
	await _seconds(0.3)
	_mark("open the book")
	SceneRouter.current_scene_node.call(&"open_table")
	await _seconds(1.5)


func _hitch_shop() -> void:
	_mark("go to the shop")
	await _stage_shop()


func _hitch_pastry_time() -> void:
	_mark("start Pastry Time")
	await _stage_pastry_time()


func _hitch_grimoire() -> void:
	_mark("open the grimoire")
	await _stage_grimoire()


func _hitch_grimoire_filter() -> void:
	_mark("filter")
	SceneRouter.current_scene_node.call(&"_rebuild")
	await _seconds(0.3)


func _hitch_spore_card() -> void:
	var card := (load("res://core/ui/card_view.tscn") as PackedScene).instantiate() as CardView
	card.card = load("res://data/cards/spore.tres") as CardData
	_mark("show a Spore")
	add_child(card)
	await _seconds(0.3)
	card.queue_free()
	await _seconds(0.1)
#endregion


#region Switches
## Turns a switch off; returns how many things that changed. Its parts, all optional (see switches.json):
## hide [selectors], stop [selectors] (their _process and _physics_process), freeze [selectors] (with everything below),
## set [{nodes, property, value}], environment {property: value}, root {property: value} (the main viewport),
## static [{script, property, value}] (a static var: to compare two ways of doing a thing in one build),
## shader [{from, to | code}] (swaps it in every material on screen), uniform [{shader, name, value}], paused true.
func _switch_off(parts: Dictionary) -> Dictionary:
	_switch_on()
	var touched: int = 0
	for part: String in parts:
		var value: Variant = parts[part]
		match part:
			"hide":
				for node: Node in _select_all(value):
					if &"visible" in node and bool(node.get(&"visible")):
						touched += _change(node, ^"visible", false, true)
			"stop":
				for node: Node in _select_all(value):
					touched += int(_stop(node))
			"freeze":
				for node: Node in _select_all(value):
					touched += _change(node, ^"process_mode", Node.PROCESS_MODE_DISABLED, true)
			"set":
				for entry: Dictionary in value:
					for node: Node in _select_all(entry["nodes"]):
						touched += _change(node, NodePath(str(entry["property"])), _value(entry["value"]), true)
			"environment":
				var environment: Environment = get_tree().root.find_world_3d().environment
				for property: String in value if environment != null else {}:
					touched += _change(environment, NodePath(property), _value(value[property]), true)
			"root":
				for property: String in value:
					touched += _change(get_tree().root, NodePath(property), _value(value[property]), true)
			"shader":
				for entry: Dictionary in value:
					var other: Shader = _other_shader(entry)
					for material: ShaderMaterial in _materials_with(str(entry["from"])):
						touched += _change(material, ^"shader", other)
			"uniform":
				for entry: Dictionary in value:
					for material: ShaderMaterial in _materials_with(str(entry["shader"])):
						touched += _change(material, NodePath("shader_parameter/" + str(entry["name"])), _value(entry["value"]))
			"static":
				for entry: Dictionary in value:
					var script := load(str(entry["script"])) as Script
					var name_: StringName = StringName(str(entry["property"]))
					var before: Variant = script.get(name_)
					script.set(name_, _value(entry["value"]))
					_undo.append(func() -> void: script.set(name_, before))
					touched += 1
			"paused":
				get_tree().paused = true
				_undo.append(func() -> void: get_tree().paused = false)
				touched += 1
			"about":
				pass
			_:
				return {"error": "unknown part \"%s\" in a switch" % part}
	return {"touched": touched}


## Puts everything back. Returns how many of the changes the game itself had undone meanwhile (their cost is then
## measured too low).
func _switch_on() -> int:
	var lost: int = 0
	for entry: Array in _held:
		if is_instance_valid(entry[0]) and (entry[0] as Object).get_indexed(entry[1]) != entry[2]:
			lost += 1
	_held.clear()
	_undo.reverse()
	for undo: Callable in _undo:
		undo.call()
	_undo.clear()
	return lost


## 1 when it changed something, 0 when [param object] already was like that.
func _change(object: Object, property: NodePath, value: Variant, watched: bool = false) -> int:
	var before: Variant = object.get_indexed(property)
	object.set_indexed(property, value)
	if object.get_indexed(property) == before:
		return 0
	if watched:
		_held.append([object, property, object.get_indexed(property)])
	var id: int = object.get_instance_id()
	_undo.append(func() -> void:
		if is_instance_id_valid(id):
			instance_from_id(id).set_indexed(property, before))
	return 1


func _stop(node: Node) -> bool:
	var process: bool = node.is_processing()
	var physics: bool = node.is_physics_processing()
	if not process and not physics:
		return false
	node.set_process(false)
	node.set_physics_process(false)
	var id: int = node.get_instance_id()
	_undo.append(func() -> void:
		if is_instance_id_valid(id):
			(instance_from_id(id) as Node).set_process(process)
			(instance_from_id(id) as Node).set_physics_process(physics))
	return true


## JSON has no colours or vectors: "var:Color(1, 0, 0, 1)" is read as Godot writes it.
func _value(value: Variant) -> Variant:
	return str_to_var((value as String).trim_prefix("var:")) if value is String and (value as String).begins_with("var:") else value


## Nodes of a list of selectors: "ClassOrScriptClass", "@group", "name:Pattern*", "script:file.gd"; "A >> B" is every B
## below an A.
func _select_all(selectors: Variant) -> Array[Node]:
	var found: Dictionary[Node, bool] = {}
	for selector: String in (selectors if selectors is Array else [selectors]):
		var from: Array[Node] = [get_tree().root]
		for step: String in selector.split(">>"):
			var next: Dictionary[Node, bool] = {}
			for root: Node in from:
				for node: Node in _all_nodes(root):
					if node != root and _matches(node, step.strip_edges()):
						next[node] = true
			from.assign(next.keys())
		for node: Node in from:
			found[node] = true
	var nodes: Array[Node] = []
	nodes.assign(found.keys())
	return nodes


func _matches(node: Node, step: String) -> bool:
	if step.begins_with("@"):
		return node.is_in_group(step.substr(1))
	if step.begins_with("name:"):
		return String(node.name).match(step.trim_prefix("name:"))
	if step.begins_with("script:"):
		var script := node.get_script() as Script
		return script != null and script.resource_path.get_file() == step.trim_prefix("script:")
	return _is_a(node, step)


func _is_a(node: Node, kind: String) -> bool:
	if node.is_class(kind):
		return true
	var script := node.get_script() as Script
	while script != null:
		if script.get_global_name() == StringName(kind):
			return true
		script = script.get_base_script()
	return false


## [param root] and everything below it, the probe itself left out.
func _all_nodes(root: Node) -> Array[Node]:
	var nodes: Array[Node] = [root]
	var i: int = 0
	while i < nodes.size():
		for child: Node in nodes[i].get_children(true):
			if child != host:
				nodes.append(child)
		i += 1
	return nodes


func _other_shader(entry: Dictionary) -> Shader:
	if entry.has("to"):
		return load(str(entry["to"])) as Shader
	var code: String = str(entry["code"])
	if not _made_shaders.has(code):
		_made_shaders[code] = Shader.new()
		_made_shaders[code].code = code
	return _made_shaders[code]


func _materials_with(shader_path: String) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	for node: Node in _all_nodes(get_tree().root):
		for material: Material in _materials_of(node):
			var shaded := material as ShaderMaterial
			if shaded != null and shaded.shader != null and shaded.shader.resource_path == shader_path and not found.has(shaded):
				found.append(shaded)
	return found


func _materials_of(node: Node) -> Array[Material]:
	var found: Array[Material] = []
	if node is CanvasItem:
		found.append((node as CanvasItem).material)
	# Set on the canvas item itself, past the node's own material.
	if node is CardView:
		found.append(node.get(&"_face") as Material)
	var shape := node as GeometryInstance3D
	if shape == null:
		return found
	found.append(shape.material_override)
	var mesh: Mesh = null
	if shape is MeshInstance3D:
		mesh = (shape as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count() if mesh != null else 0:
			found.append((shape as MeshInstance3D).get_active_material(i))
	elif shape is MultiMeshInstance3D and (shape as MultiMeshInstance3D).multimesh != null:
		mesh = (shape as MultiMeshInstance3D).multimesh.mesh
		for i: int in mesh.get_surface_count() if mesh != null else 0:
			found.append(mesh.surface_get_material(i))
	return found
#endregion


#region What the scene holds
func _info() -> Dictionary:
	var scripts: Dictionary[String, int] = {}
	var physics_scripts: Dictionary[String, int] = {}
	var shaders: Dictionary[String, int] = {}
	var shown: Dictionary[String, int] = {}
	var views: Array[String] = []
	for node: Node in _all_nodes(get_tree().root):
		var script := node.get_script() as Script
		var kind: String = node.get_class()
		if script != null:
			kind = String(script.get_global_name()) if script.get_global_name() != &"" else script.resource_path.get_file()
		if node.can_process() and script != null:
			if node.is_processing():
				_count(scripts, kind)
			if node.is_physics_processing():
				_count(physics_scripts, kind)
		var visible_now: bool = (node is Node3D and (node as Node3D).is_visible_in_tree()) \
				or (node is CanvasItem and (node as CanvasItem).is_visible_in_tree())
		if visible_now:
			if node is VisualInstance3D or node is CPUParticles2D or node is GPUParticles2D:
				_count(shown, node.get_class())
			for material: Material in _materials_of(node):
				if material is ShaderMaterial and (material as ShaderMaterial).shader != null:
					_count(shaders, (material as ShaderMaterial).shader.resource_path.get_file())
		if node is SubViewport:
			views.append("%s %s mode %d" % [get_tree().root.get_path_to(node), (node as SubViewport).size,
					(node as SubViewport).render_target_update_mode])
	# The mean of some frames: on phones the bakery's cauldron is not drawn in every one.
	var drawn: Vector3 = Vector3.ZERO
	for i: int in 20:
		await RenderingServer.frame_post_draw
		drawn += Vector3(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 20.0
	var environment: Environment = get_tree().root.find_world_3d().environment
	return {
		"draw_calls": roundi(drawn.x), "objects": roundi(drawn.y), "primitives": roundi(drawn.z),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"window": str(DisplayServer.window_get_size()), "scale_3d": get_tree().root.scaling_3d_scale,
		"msaa_3d": get_tree().root.msaa_3d, "touch": InputMode.is_touch(),
		"glow": environment != null and environment.glow_enabled, "fog": environment != null and environment.fog_enabled,
		"process": scripts, "physics_process": physics_scripts, "shown": shown, "shaders": shaders, "subviewports": views,
	}


func _count(into: Dictionary[String, int], key: String) -> void:
	into[key] = into.get(key, 0) + 1
#endregion
