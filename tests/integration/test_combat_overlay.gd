extends RoutedTest
## The combat scene as an overlay over a world stage (Explorable Abyss SDD 7): it never routes, reports the
## result once, asks the stage to act out lunges, hits and deaths, and its badges follow the stage anchors.

const K = preload("res://tests/support/combat_test_kit.gd")
const D = preload("res://tests/support/combat_scene_driver.gd")
const R = Targeting.Rule


## Records every call and returns fixed anchors (one column per slot).
class FakeStage:
	extends CombatStage
	var calls: Array[String] = []
	var anchors: Dictionary[int, Vector2] = {
		CombatStage.WITCH: Vector2(500, 500), CombatStage.FAMILIAR: Vector2(400, 560),
		0: Vector2(1100, 480), 1: Vector2(1400, 470),
	}

	func get_screen_anchor(slot: int) -> Vector2:
		return anchors.get(slot, Vector2.INF)

	func play_lunge(slot: int, target_slot: int, _duration: float) -> void:
		calls.append("lunge %d>%d" % [slot, target_slot])

	func play_cast(kind: int, target_slots: Array[int], tier: int, _duration: float, _landing_delay: float = 0.0) -> void:
		calls.append("cast %d>%s t%d" % [kind, target_slots, tier])

	func play_hit(slot: int, _duration: float) -> void:
		calls.append("hit %d" % slot)

	func play_death(slot: int, _duration: float) -> void:
		calls.append("death %d" % slot)

	func count(prefix: String) -> int:
		return calls.filter(func(c: String) -> bool: return c.begins_with(prefix)).size()


## Records the camera shots the scene names; depth and settings are set by the test.
class ShotStage:
	extends FakeStage
	var settings: FightCameraSettings
	var depth: bool = true
	var shots: Array[String] = []
	var order: Array[String] = []

	func get_shot_settings() -> FightCameraSettings:
		return settings

	func is_depth_staged() -> bool:
		return depth

	func play_shot(shot: int, slot: int, _intensity: float, _duration: float) -> void:
		var name: String = (CombatStage.Shot.keys()[shot] as String)
		shots.append("%s %d" % [name, slot])
		order.append(name)

	func clear_shots() -> void:
		order.append("CLEAR")


func _shot_stage(with_settings: bool = true) -> ShotStage:
	var stage := ShotStage.new()
	stage.settings = FightCameraSettings.new() if with_settings else null
	return stage


## A fight whose two enemies both hit the witch on the first enemy turn.
func _two_enemy_request() -> CombatRequest:
	var hit: EnemyActionData = K.action([K.dmg(2)], R.OPPONENT_FRONT, "Poke")
	var deck: Array[CardData] = []
	for i: int in 12:
		deck.append(K.card(1, [K.dmg(1)], R.OPPONENT_FRONT, "Jab", CardData.Kind.ATTACK))
	return D.request(deck, [K.enemy(40, [hit], "A"), K.enemy(40, [hit], "B")], 40, 7)


func _end_turn_in(scene: CombatScene) -> void:
	scene.end_turn()
	await scene.wait_until_idle()


func test_enemy_turn_names_shots_in_order_and_settles_before_input() -> void:
	var stage: ShotStage = _shot_stage()
	var payload: Dictionary = D.payload(_two_enemy_request(), false, false)
	payload[CombatScene.KEY_STAGE] = stage
	payload[CombatScene.KEY_CAMERA_MOTION_DISABLED] = false
	var scene: CombatScene = SceneRouter.instantiate(&"combat", payload) as CombatScene
	scene.beat_seconds = 0.01
	host.add_child(scene)
	await scene.wait_until_idle()
	assert_eq(stage.order.size(), 0, "turn 1 and the opening deal: no shot, no settle")
	await _end_turn_in(scene)
	assert_eq(stage.order.slice(0, 5), ["ENEMY_ACT", "KICK", "ENEMY_ACT", "KICK", "HOME"] as Array[String])
	assert_eq(stage.order.back(), "CLEAR", "settled before input")
	assert_eq(stage.shots[0], "ENEMY_ACT 0")
	assert_eq(stage.shots[2], "ENEMY_ACT 1")


func test_no_shots_when_instant_motion_disabled_or_no_settings() -> void:
	var cases: Array[Dictionary] = [
		{"instant": true, "disabled": false, "settings": true},
		{"instant": false, "disabled": true, "settings": true},
		{"instant": false, "disabled": false, "settings": false},
	]
	for c: Dictionary in cases:
		var stage: ShotStage = _shot_stage(c.settings)
		var payload: Dictionary = D.payload(_two_enemy_request(), c.instant, false)
		payload[CombatScene.KEY_STAGE] = stage
		payload[CombatScene.KEY_CAMERA_MOTION_DISABLED] = c.disabled
		var scene: CombatScene = SceneRouter.instantiate(&"combat", payload) as CombatScene
		scene.beat_seconds = 0.01
		host.add_child(scene)
		await scene.wait_until_idle()
		await _end_turn_in(scene)
		var moves: Array[String] = stage.order.filter(func(n: String) -> bool: return n == "ENEMY_ACT" or n == "KICK")
		assert_eq(moves.size(), 0, "no push-in or kick for %s" % [c])
		if c.instant or not c.settings:
			assert_eq(stage.order.size(), 0, "nothing at all for %s" % [c])
		scene.queue_free()


func _overlay(req: CombatRequest, stage: FakeStage) -> CombatScene:
	var payload: Dictionary = D.payload(req, true, true)
	payload[CombatScene.KEY_STAGE] = stage
	var scene: CombatScene = SceneRouter.instantiate(&"combat", payload) as CombatScene
	host.add_child(scene)
	await scene.wait_until_idle()
	return scene


func test_overlay_fight_uses_the_stage_and_never_routes() -> void:
	var hit: EnemyActionData = K.action([K.dmg(2)], R.OPPONENT_FRONT, "Poke")
	var deck: Array[CardData] = []
	for i: int in 12:
		deck.append(K.card(1, [K.dmg(3)], R.OPPONENT_FRONT, "Jab", CardData.Kind.ATTACK))
	var req: CombatRequest = D.request(deck, [K.enemy(4, [hit], "A"), K.enemy(30, [hit], "B")], 40, 7)
	var stage := FakeStage.new()
	var routed_before: StringName = SceneRouter.current_scene_id
	var scene: CombatScene = await _overlay(req, stage)
	var results: Array[CombatResult] = []
	scene.combat_finished.connect(func(r: CombatResult) -> void: results.append(r))
	var engine: CombatEngine = scene.get_engine()
	assert_true(scene.is_overlay())
	assert_eq(scene.get_stage_slot(engine.witch), CombatStage.WITCH)
	assert_eq(scene.get_stage_slot(engine.enemies[1]), 1, "enemies keep their encounter index")

	# Badges are badge-only and sit with their bottom centre on the anchor.
	await get_tree().process_frame
	var witch_view: CombatantView = scene.get_combatant_view(engine.witch)
	assert_true(witch_view.is_badge_only())
	var bottom: Vector2 = witch_view.get_global_rect().position + Vector2(witch_view.size.x * 0.5, witch_view.size.y)
	assert_almost_eq(bottom, stage.anchors[CombatStage.WITCH], Vector2.ONE, "witch badge on its anchor")
	stage.anchors[1] = Vector2(1500, 300)
	await get_tree().process_frame
	var b_view: CombatantView = scene.get_combatant_view(engine.enemies[1])
	assert_almost_eq(b_view.get_global_rect().get_center().x, 1500.0, 1.0, "badge follows a moving anchor")
	stage.anchors.erase(1)
	await get_tree().process_frame
	assert_false(b_view.visible, "no anchor: badge hidden")
	stage.anchors[1] = Vector2(1400, 470)

	var turns: int = D.play_until_over(scene)
	assert_true(engine.is_over(), "fight over after %d turns" % turns)
	assert_eq(engine.outcome, CombatEngine.Outcome.WON)
	assert_eq(stage.count("lunge -1"), 0, "the witch never lunges: Obi casts")
	assert_gt(stage.count("cast 0>[0]"), 0, "Obi casts an attack bolt at the front enemy")
	assert_gt(stage.count("hit 0"), 0, "the front enemy is hit")
	assert_gt(stage.count("death 0"), 0, "enemy A falls")
	assert_gt(stage.count("death 1"), 0, "enemy B falls")
	assert_gt(stage.count("lunge 1>-1") + stage.count("hit -1"), 0, "B acted on the witch")
	assert_eq(results.size(), 1, "combat_finished emitted once")
	scene.return_to_caller()
	scene.finish(true)
	assert_eq(results.size(), 1, "still once")
	assert_eq(SceneRouter.current_scene_id, routed_before, "the overlay never routed")


func test_finish_reports_without_routing() -> void:
	var req: CombatRequest = D.request([K.card(1, [])], [K.enemy(10)], 20, 3)
	var routed_before: StringName = SceneRouter.current_scene_id
	var scene: CombatScene = await _overlay(req, FakeStage.new())
	var results: Array[CombatResult] = []
	scene.combat_finished.connect(func(r: CombatResult) -> void: results.append(r))
	scene.finish(false)
	assert_eq(results.size(), 1)
	assert_false(results[0].won)
	assert_eq(SceneRouter.current_scene_id, routed_before, "no route")
	assert_false(SceneRouter.is_changing(), "no route pending")
	assert_true(is_instance_valid(scene))
