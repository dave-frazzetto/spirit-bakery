extends Node
## Screenshot probe for the enemy badges (tools/web_shots, runs invisibly in a web build): starts a dungeon run in its
## first stitched room, swaps the first depth-capable enemy group for a chosen line-up, fights it as the real overlay
## and saves shots with several statuses, shield, block, Swell and on-death traits on the enemies.
## The PARAMS line below is rewritten by a script per shot: enemies (ids of data/enemies), FLAT (the flat row), the
## shot name. Also takes a second shot after a card is dragged over the first enemy (aim zone).
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> <this probe> <png prefix> 1920x1080 [?touch=1]

const PARAMS := {"enemies": ["ember_mite", "shell_beetle"], "flat": false, "name": "two"}

var host: Node


func _make_encounter(ids: Array) -> EncounterData:
	var encounter := EncounterData.new()
	var foes: Array[EnemyData] = []
	for id: String in ids:
		foes.append(load("res://data/enemies/%s.tres" % id) as EnemyData)
	encounter.enemies = foes
	return encounter


func _wait_frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var run_node: DungeonRun = null
	for i: int in 400:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	run_node.instant = false
	if PARAMS["flat"]:
		var layout: FightLayoutSettings = (world.fight_layout if world.fight_layout != null else FightLayoutSettings.new()).duplicate()
		layout.depth_enabled = false
		world.fight_layout = layout
	var picked: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		enemy.encounter = _make_encounter(PARAMS["enemies"])
		if world.plan_fight(enemy).is_depth() != PARAMS["flat"]:
			picked = enemy
			break
	if picked == null:
		picked = world.get_enemies()[0]
	world.get_rules().tick(100.0)
	world.trigger_encounter(picked)
	var scene: CombatScene = null
	for i: int in 900:
		await get_tree().process_frame
		scene = run_node.get_combat_overlay() as CombatScene
		if scene != null and not scene.is_animating() and scene.modulate.a > 0.99:
			break
	await get_tree().create_timer(1.5).timeout
	_dress(scene)
	await get_tree().create_timer(1.0).timeout
	await host.shot(String(PARAMS["name"]))
	# A card dragged over the actor of the last enemy (between its head and feet columns): aim arrow and preview.
	var engine: CombatEngine = scene.get_engine()
	var last: Combatant = engine.enemies[engine.enemies.size() - 1]
	var slot: int = scene.get_stage_slot(last)
	var stage: CombatStage = scene._stage
	scene.begin_drag(1)
	scene.drag_to(stage.get_screen_point(slot))
	await get_tree().create_timer(0.4).timeout
	await host.shot(String(PARAMS["name"]) + "_aim")
	scene._drag.cancel()


## Statuses, shield, block, Swell and traits on every enemy, through the engine, then the view state is rebuilt.
func _dress(scene: CombatScene) -> void:
	var engine: CombatEngine = scene.get_engine()
	var weak: StatusEffect = load("res://data/statuses/weak.tres")
	var frail: StatusEffect = load("res://data/statuses/frail.tres")
	var poison: StatusEffect = load("res://data/statuses/poison.tres")
	var craving: StatusEffect = load("res://data/statuses/craving.tres")
	var sleep: StatusEffect = load("res://data/statuses/sleep.tres")
	var recoil: StatusEffect = load("res://data/statuses/recoil.tres")
	for i: int in engine.enemies.size():
		var enemy: Combatant = engine.enemies[i]
		if i % 4 == 0:
			enemy.add_status(weak, 2)
			enemy.add_status(frail, 3)
			enemy.add_status(poison, 4)
			enemy.add_status(craving, 1)
			enemy.add_status(recoil, 2)
			enemy.attack_bonus = 2
			enemy.shield_charges = 2
			enemy.block = 6
		elif i % 4 == 1:
			enemy.add_status(poison, 3)
			enemy.block = 4
			enemy.attack_bonus = 1
		elif i % 4 == 2:
			enemy.add_status(weak, 1)
			enemy.add_status(sleep, 1)
		else:
			enemy.shield_charges = 1
			enemy.add_status(frail, 2)
			enemy.block = 3
	var old: CombatViewState = scene.get_view_state()
	var fresh: CombatViewState = CombatViewState.from_engine(engine)
	fresh.intents = old.intents
	scene._state = fresh
	scene._refresh_all()
