extends GutTest
## ShotPlan: which camera shot a combat event asks for. In-memory settings, no data/ values.

const Kit = preload("res://tests/support/combat_test_kit.gd")

var settings: FightCameraSettings
var witch: Combatant
var foe_a: Combatant
var foe_b: Combatant
var ctx: ShotPlan.Context


func before_each() -> void:
	settings = FightCameraSettings.new()
	witch = Combatant.make_witch(20, 20)
	foe_a = Combatant.make_enemy(Kit.enemy(10))
	foe_b = Combatant.make_enemy(Kit.enemy(10))
	ctx = ShotPlan.Context.new()
	ctx.slots = {foe_a: 0, foe_b: 1}
	ctx.witch = witch
	ctx.settings = settings
	ctx.depth = true
	ctx.enemy_turn = true


func _action(attacks: bool) -> EnemyActionData:
	var effects: Array[CardEffect] = []
	if attacks:
		effects.append(Kit.dmg(3))
	var a: EnemyActionData = Kit.action(effects)
	if not attacks:
		a.intent = EnemyActionData.Intent.DEFEND
	return a


func _act(source: Combatant, attacks: bool = true) -> CombatEvent:
	var e := CombatEvent.new()
	e.type = CombatEvent.Type.ACTIVATION
	e.source = source
	e.action = _action(attacks)
	return e


func _dmg(source: Combatant, target: Combatant, amount: int, blocked: int = 0) -> CombatEvent:
	var e := CombatEvent.new()
	e.type = CombatEvent.Type.DAMAGE
	e.source = source
	e.target = target
	e.amount = amount
	e.blocked = blocked
	return e


func _simple(type: CombatEvent.Type) -> CombatEvent:
	var e := CombatEvent.new()
	e.type = type
	return e


func test_witch_activation_has_no_shot() -> void:
	var e: CombatEvent = _act(witch)
	assert_true(ShotPlan.plan(e, ctx).is_none())


func test_one_enemy_act_per_acting_enemy_in_order() -> void:
	var first: ShotPlan.Result = ShotPlan.plan(_act(foe_a), ctx)
	var second: ShotPlan.Result = ShotPlan.plan(_act(foe_b), ctx)
	assert_eq(first.shot, CombatStage.Shot.ENEMY_ACT)
	assert_eq(first.slot, 0)
	assert_eq(second.shot, CombatStage.Shot.ENEMY_ACT)
	assert_eq(second.slot, 1)


func test_skipped_and_dead_enemies_have_no_shot() -> void:
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.TURN_SKIPPED), ctx).is_none())
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_DIED), ctx).is_none())
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_TURN_STARTED), ctx).is_none())


func test_non_attack_pushes_less() -> void:
	var hit: ShotPlan.Result = ShotPlan.plan(_act(foe_a, true), ctx)
	var guard: ShotPlan.Result = ShotPlan.plan(_act(foe_a, false), ctx)
	assert_almost_eq(guard.intensity, hit.intensity * settings.non_attack_push_fraction, 0.0001)


func test_kick_grows_with_damage_and_caps() -> void:
	var small: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 1), ctx)
	var big: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, settings.kick_full_damage), ctx)
	var huge: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, settings.kick_full_damage * 5), ctx)
	assert_eq(small.shot, CombatStage.Shot.KICK)
	assert_gt(big.intensity, small.intensity)
	assert_almost_eq(huge.intensity, big.intensity, 0.0001)
	assert_almost_eq(huge.intensity, settings.kick_max_size, 0.0001)


func test_fully_blocked_is_a_lighter_clank() -> void:
	var clank: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 0, 4), ctx)
	var small: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 1), ctx)
	assert_eq(clank.shot, CombatStage.Shot.KICK)
	assert_lt(clank.intensity, small.intensity)
	assert_true(ShotPlan.plan(_dmg(foe_a, witch, 0, 0), ctx).is_none())


func test_partial_block_kicks_by_the_amount_through() -> void:
	var partial: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 6, 5), ctx)
	var plain: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 6, 0), ctx)
	assert_almost_eq(partial.intensity, plain.intensity, 0.0001)


func test_no_kick_for_ticks_or_damage_on_enemies() -> void:
	var tick: CombatEvent = _dmg(witch, witch, 2)
	tick.status = PoisonStatus.new()
	assert_true(ShotPlan.plan(tick, ctx).is_none())
	assert_true(ShotPlan.plan(_dmg(witch, foe_a, 5), ctx).is_none())
	ctx.enemy_turn = false
	assert_true(ShotPlan.plan(_dmg(foe_a, witch, 5), ctx).is_none())


func test_speed_tables() -> void:
	var x1: ShotPlan.Result = ShotPlan.plan(_act(foe_a), ctx)
	ctx.speed = 2.0
	var x2: ShotPlan.Result = ShotPlan.plan(_act(foe_a), ctx)
	ctx.speed = 4.0
	var x4: ShotPlan.Result = ShotPlan.plan(_act(foe_a), ctx)
	assert_lt(x2.duration, x1.duration)
	assert_lt(x4.duration, x2.duration)
	assert_lt(x4.intensity, x1.intensity)
	assert_almost_eq(x4.duration, settings.push_in_seconds * settings.time_scale(4.0), 0.0001)
	ctx.speed = 3.0
	assert_almost_eq(ShotPlan.plan(_act(foe_a), ctx).intensity, x2.intensity, 0.0001)
	ctx.speed = 0.5
	assert_almost_eq(ShotPlan.plan(_act(foe_a), ctx).intensity, 1.0 * settings.push_scale(0.5), 0.0001)
	assert_almost_eq(settings.push_scale(0.5), 1.0, 0.0001)


func test_kick_durations_follow_speed() -> void:
	var x1: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 4), ctx)
	ctx.speed = 4.0
	var x4: ShotPlan.Result = ShotPlan.plan(_dmg(foe_a, witch, 4), ctx)
	assert_lt(x4.duration, x1.duration)
	assert_lt(x4.intensity, x1.intensity)


func test_home_after_acting_enemy_and_capped() -> void:
	var turn: CombatEvent = _simple(CombatEvent.Type.PLAYER_TURN_STARTED)
	ctx.acted_this_turn = false
	assert_true(ShotPlan.plan(turn, ctx).is_none(), "turn 1 / nobody acted: no HOME")
	ctx.acted_this_turn = true
	var home: ShotPlan.Result = ShotPlan.plan(turn, ctx)
	assert_eq(home.shot, CombatStage.Shot.HOME)
	assert_eq(home.slot, CombatStage.WITCH)
	assert_lte(home.duration, settings.max_added_seconds)
	ctx.speed = 4.0
	assert_lte(ShotPlan.plan(turn, ctx).duration, settings.max_added_seconds * settings.time_scale(4.0) + 0.0001)


func test_home_when_frame_dirty() -> void:
	var turn: CombatEvent = _simple(CombatEvent.Type.PLAYER_TURN_STARTED)
	ctx.frame_dirty = true
	assert_eq(ShotPlan.plan(turn, ctx).shot, CombatStage.Shot.HOME)


func test_instant_plans_nothing() -> void:
	ctx.instant = true
	ctx.acted_this_turn = true
	ctx.frame_dirty = true
	for e: CombatEvent in [_act(foe_a), _dmg(foe_a, witch, 5), _simple(CombatEvent.Type.PLAYER_TURN_STARTED)]:
		assert_true(ShotPlan.plan(e, ctx).is_none())


func test_motion_disabled() -> void:
	ctx.motion_disabled = true
	ctx.acted_this_turn = true
	assert_true(ShotPlan.plan(_act(foe_a), ctx).is_none())
	assert_true(ShotPlan.plan(_dmg(foe_a, witch, 5), ctx).is_none())
	var turn: CombatEvent = _simple(CombatEvent.Type.PLAYER_TURN_STARTED)
	assert_true(ShotPlan.plan(turn, ctx).is_none(), "clean frame: no HOME")
	ctx.frame_dirty = true
	var home: ShotPlan.Result = ShotPlan.plan(turn, ctx)
	assert_eq(home.shot, CombatStage.Shot.HOME)
	assert_eq(home.duration, 0.0)


func test_flat_row_has_kicks_and_reframes_only() -> void:
	ctx.depth = false
	ctx.acted_this_turn = true
	assert_true(ShotPlan.plan(_act(foe_a), ctx).is_none())
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.PLAYER_TURN_STARTED), ctx).is_none(), "no push-in to undo")
	assert_eq(ShotPlan.plan(_dmg(foe_a, witch, 5), ctx).shot, CombatStage.Shot.KICK)
	ctx.frame_dirty = true
	assert_eq(ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_SPAWNED), ctx).shot, CombatStage.Shot.HOME, "the flat row re-frames too")
	assert_eq(ShotPlan.plan(_simple(CombatEvent.Type.PLAYER_TURN_STARTED), ctx).shot, CombatStage.Shot.HOME)


func test_a_spawn_or_death_reframes_at_once_in_any_turn() -> void:
	ctx.frame_dirty = true
	for enemy_turn: bool in [false, true]:
		ctx.enemy_turn = enemy_turn
		for type: CombatEvent.Type in [CombatEvent.Type.ENEMY_SPAWNED, CombatEvent.Type.ENEMY_DIED]:
			var home: ShotPlan.Result = ShotPlan.plan(_simple(type), ctx)
			assert_eq(home.shot, CombatStage.Shot.HOME)
			assert_almost_eq(home.duration, minf(settings.home_ease_seconds, settings.max_added_seconds), 0.0001)
	ctx.speed = 4.0
	assert_lt(ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_SPAWNED), ctx).duration, minf(settings.home_ease_seconds, settings.max_added_seconds),
			"scaled by the playback speed")
	ctx.frame_dirty = false
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_DIED), ctx).is_none(), "nothing changed (the last enemy fell): no shot")


func test_instant_or_still_camera_snaps_the_reframe() -> void:
	ctx.frame_dirty = true
	ctx.instant = true
	var snap: ShotPlan.Result = ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_SPAWNED), ctx)
	assert_eq(snap.shot, CombatStage.Shot.HOME, "instant play still re-frames")
	assert_eq(snap.duration, 0.0)
	ctx.instant = false
	ctx.motion_disabled = true
	snap = ShotPlan.plan(_simple(CombatEvent.Type.ENEMY_DIED), ctx)
	assert_eq(snap.shot, CombatStage.Shot.HOME)
	assert_eq(snap.duration, 0.0)


func test_fight_ended_has_no_shot() -> void:
	assert_true(ShotPlan.plan(_simple(CombatEvent.Type.FIGHT_ENDED), ctx).is_none())


func _ended(text: String) -> CombatEvent:
	var e := _simple(CombatEvent.Type.FIGHT_ENDED)
	e.text = text
	return e


func test_won_depth_fight_gives_victory() -> void:
	ctx.banner_seconds = 1.0
	var r: ShotPlan.Result = ShotPlan.plan(_ended("won"), ctx)
	assert_eq(r.shot, CombatStage.Shot.VICTORY)
	assert_eq(r.slot, CombatStage.WITCH)
	assert_almost_eq(r.duration, settings.victory_ease_seconds, 0.0001)


func test_victory_has_no_shot_when_it_cannot_play() -> void:
	ctx.banner_seconds = 1.0
	assert_true(ShotPlan.plan(_ended("lost"), ctx).is_none(), "lost")
	ctx.depth = false
	assert_true(ShotPlan.plan(_ended("won"), ctx).is_none(), "flat row")
	ctx.depth = true
	ctx.motion_disabled = true
	assert_true(ShotPlan.plan(_ended("won"), ctx).is_none(), "motion disabled")
	ctx.motion_disabled = false
	ctx.instant = true
	assert_true(ShotPlan.plan(_ended("won"), ctx).is_none(), "instant")
	ctx.instant = false
	ctx.banner_seconds = 0.0
	assert_true(ShotPlan.plan(_ended("won"), ctx).is_none(), "no banner")


func test_victory_duration_is_divided_by_speed_and_capped_by_the_banner() -> void:
	ctx.banner_seconds = 1.0
	ctx.speed = 2.0
	var fast: ShotPlan.Result = ShotPlan.plan(_ended("won"), ctx)
	assert_almost_eq(fast.duration, minf(settings.victory_ease_seconds * settings.time_scale(2.0), settings.victory_max_banner_fraction), 0.0001)
	ctx.speed = 1.0
	ctx.banner_seconds = 0.1
	var short: ShotPlan.Result = ShotPlan.plan(_ended("won"), ctx)
	assert_almost_eq(short.duration, 0.1 * settings.victory_max_banner_fraction, 0.0001)


func test_new_fade_and_backdrop_resources_load_and_are_sane() -> void:
	var layout: FightLayoutSettings = load("res://data/dungeon/fight_layout.tres") as FightLayoutSettings
	assert_not_null(layout)
	assert_lt(layout.bystander_alpha, 1.0)
	assert_gte(layout.fade_out_seconds, 0.0)
	assert_gte(layout.fade_in_seconds, 0.0)
	assert_gte(layout.badge_slide_max_px, 0.0)
	var backdrop: AbyssBackdropSettings = load("res://data/dungeon/abyss_backdrop_settings.tres") as AbyssBackdropSettings
	assert_not_null(backdrop)
	assert_true(settings.victory_max_banner_fraction <= 1.0)

