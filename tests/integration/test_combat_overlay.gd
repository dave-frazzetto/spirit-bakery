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
	## Like the world stage: a spawn or a death marks the frame dirty, a HOME shot cleans it.
	var dirty: bool = false

	func get_shot_settings() -> FightCameraSettings:
		return settings

	func is_depth_staged() -> bool:
		return depth

	func is_frame_dirty() -> bool:
		return dirty

	func add_enemy_actor(slot: int, _near_slot: int, _enemy: EnemyData, _in_front: bool = false) -> void:
		order.append("SPAWN")
		anchors[slot] = Vector2(1500, 480)
		dirty = true

	func play_death(slot: int, duration: float) -> void:
		super.play_death(slot, duration)
		order.append("DEATH")
		dirty = true

	func play_shot(shot: int, slot: int, _intensity: float, _duration: float) -> void:
		var name: String = (CombatStage.Shot.keys()[shot] as String)
		shots.append("%s %d" % [name, slot])
		order.append(name)
		if shot == CombatStage.Shot.HOME:
			dirty = false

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


## A split during the player's own turn re-frames at once (the card's playback), in depth and in the flat row, at
## any speed (instant snaps), and the camera is settled before input opens again.
func test_a_split_during_the_player_turn_reframes_before_input() -> void:
	var mite: EnemyData = K.enemy(5, [K.action([K.dmg(1)])], "Mite")
	var sac: EnemyData = K.with_on_death(K.enemy(1, [K.action([K.dmg(1)])], "Sac"), [K.spawn_fx(mite, 2)])
	for c: Dictionary in [{"depth": true, "instant": false}, {"depth": false, "instant": false}, {"depth": true, "instant": true}]:
		var deck: Array[CardData] = []
		for i: int in 12:
			deck.append(K.card(1, [K.dmg(3)], R.OPPONENT_FRONT, "Jab", CardData.Kind.ATTACK))
		var stage: ShotStage = _shot_stage()
		stage.depth = c.depth
		var payload: Dictionary = D.payload(D.request(deck, [sac, K.enemy(40, [K.action([K.dmg(1)])], "B")], 40, 7), c.instant, false)
		payload[CombatScene.KEY_STAGE] = stage
		payload[CombatScene.KEY_CAMERA_MOTION_DISABLED] = false
		var scene: CombatScene = SceneRouter.instantiate(&"combat", payload) as CombatScene
		scene.beat_seconds = 0.01
		host.add_child(scene)
		await scene.wait_until_idle()
		assert_true(scene.play_hand_card(0, 0), "the jab kills the sac")
		await scene.wait_until_idle()
		var death: int = stage.order.find("DEATH")
		var spawn: int = stage.order.find("SPAWN")
		assert_gte(death, 0, "%s" % [c])
		assert_gt(spawn, death)
		assert_eq(stage.order[death + 1], "HOME", "the death re-frames at once (%s)" % [c])
		assert_eq(stage.order[spawn + 1], "HOME", "and so does each spawn (%s)" % [c])
		assert_eq(stage.order.back(), "CLEAR", "settled before input (%s)" % [c])
		assert_false(stage.dirty)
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


## Slides every badge up by a fixed amount, as a stage that moves overlapping badges apart would.
class SlidingStage:
	extends FakeStage
	var shift: Vector2 = Vector2(0, -90)
	var sizes_seen: Dictionary[int, Vector2] = {}

	func resolve_badge_anchors(sizes: Dictionary[int, Vector2], delta: float, snap: bool = false) -> Dictionary[int, Vector2]:
		sizes_seen = sizes
		var anchors: Dictionary[int, Vector2] = super.resolve_badge_anchors(sizes, delta, snap)
		for slot: int in anchors:
			anchors[slot] += shift
		return anchors


func test_badges_follow_the_resolved_anchors_while_other_reads_stay_raw() -> void:
	var req: CombatRequest = D.request([K.card(1, [])], [K.enemy(10), K.enemy(10)], 20, 3)
	var stage := SlidingStage.new()
	var scene: CombatScene = await _overlay(req, stage)
	await get_tree().process_frame
	var engine: CombatEngine = scene.get_engine()
	var view: CombatantView = scene.get_combatant_view(engine.witch)
	var bottom: Vector2 = view.get_global_rect().position + Vector2(view.size.x * 0.5, view.size.y)
	assert_almost_eq(bottom, stage.anchors[CombatStage.WITCH] + stage.shift, Vector2.ONE, "the badge sits on the resolved anchor")
	assert_eq(stage.get_screen_anchor(CombatStage.WITCH), stage.anchors[CombatStage.WITCH], "the raw anchor is unchanged")
	assert_true(stage.sizes_seen.has(CombatStage.FAMILIAR) and stage.sizes_seen.has(0) and stage.sizes_seen.has(1), "a size per column")
	for size: Vector2 in stage.sizes_seen.values():
		assert_gt(size.x, 0.0)
	scene.finish(false)


## A stage whose enemies have split badges: the head column anchors at (x, 300), the feet column at (x, 560).
class SplitStage:
	extends FakeStage
	var feet: Dictionary[int, Vector2] = {0: Vector2(1100, 560), 1: Vector2(1400, 560)}

	func _init() -> void:
		anchors[0] = Vector2(1100, 300)
		anchors[1] = Vector2(1400, 300)

	func splits_badges(slot: int) -> bool:
		return slot >= 0

	func get_feet_anchor(slot: int) -> Vector2:
		return feet.get(slot, Vector2.INF)

	func get_screen_point(slot: int) -> Vector2:
		return (anchors[slot] + feet[slot]) * 0.5 if anchors.has(slot) and feet.has(slot) else Vector2.INF


func test_enemy_badges_split_into_a_head_column_and_a_feet_column() -> void:
	var req: CombatRequest = D.request([K.card(1, [])], [K.shielded_enemy(10, 2, [], "A"), K.enemy(10, [], "B")], 20, 3)
	var stage := SplitStage.new()
	var scene: CombatScene = await _overlay(req, stage)
	await get_tree().process_frame
	var engine: CombatEngine = scene.get_engine()
	var witch_view: CombatantView = scene.get_combatant_view(engine.witch)
	assert_false(witch_view.is_split(), "the witch keeps one column")
	var view: CombatantView = scene.get_combatant_view(engine.enemies[0])
	assert_true(view.is_split())
	# The head column stands on its anchor, the feet column hangs from its own.
	var head_bottom: Vector2 = view.get_global_rect().position + Vector2(view.size.x * 0.5, view.size.y)
	assert_almost_eq(head_bottom, stage.anchors[0], Vector2.ONE, "the intent and health bar stand on the head anchor")
	var feet: Rect2 = view.get_feet_global_rect()
	assert_almost_eq(feet.position + Vector2(feet.size.x * 0.5, 0.0), stage.feet[0], Vector2.ONE, "the effects hang from the feet")
	# Statuses, block and traits are in the feet column, health stays in the head column.
	view.show_block(5)
	view.show_statuses([{"id": &"frail", "name": "Frail", "stacks": 2, "shows_stacks": true, "icon": null, "description": "Hits weaker, blocks less."}] as Array[Dictionary], 1, 2)
	await get_tree().process_frame
	await get_tree().process_frame
	feet = view.get_feet_global_rect()
	var icon: BadgeIcon = view.get_status_row().get_icon(0)
	assert_not_null(icon)
	assert_true(feet.encloses(icon.get_global_rect()), "a status icon is in the feet column")
	assert_false(view.get_global_rect().intersects(icon.get_global_rect()), "not in the head column")
	assert_true(view.intent_tooltip_at(icon.get_global_rect().get_center()).contains("Shield"), "its tooltip answers a touch or hover over it")
	# A card dropped anywhere from the head column to the feet column, actor included, aims at this enemy.
	var zone: Rect2 = scene._drag.get_zone_rect(&"aim_0")
	assert_true(zone.has_point(stage.get_screen_point(0)), "the actor is inside the drop zone")
	assert_true(zone.has_point(stage.feet[0] + Vector2(0, 20)), "and so are the effects")
	assert_true(zone.has_point(stage.anchors[0] - Vector2(0, 20)), "and the intent")
	assert_false(zone.has_point(stage.anchors[1]), "but not the neighbour")
	scene.finish(false)
